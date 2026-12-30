# R/hub_layout.R
# 1.4.47 (owner, 25 Dec 2026): ONE layout for every tab that makes and saves visual content with Claude (or ChatGPT).
# Six collapsible boxes, always in this order (a tab without a part skips that box):
#   1 Setup          (open)      group / type drop-down - File under (Category, Domain, Topic) - Content options and model
#   2 Generate       (open)      how it works - type and Title - request - the tab's own inputs - detail + animation - buttons
#   3 Generated data (open)      the editable text Claude returned
#   4 Visual         (open)      Look - Save visualisation - the visual - Save text (collapsed)
#   5 Saved items    (open)      Category / Domain / Topic, Title - Show, Load, Delete, Refresh
#   6 More           (collapsed) Browse stored rows - Use elsewhere
# Only the LAYOUT is shared: every input keeps its id, so each tab's server code (generate, parse, save, BigQuery)
# is not touched. A collapsed box keeps its inputs; opening it tells Shiny it is shown (outputs inside draw then).

HUB_STD_CSS <- "
.hub-std{--hub-ink:#002C3C;--hub-teal:#008A82;--hub-teal2:#00A39A;--hub-muted:#4A5A63;}
.hub-box{border:1px solid var(--hub-teal);border-radius:12px;overflow:hidden;background:#fff;margin:0 0 12px 0;}
.hub-box-hd{background:var(--hub-ink);color:#fff;padding:10px 14px;display:flex;align-items:center;gap:9px;cursor:pointer;
  font-weight:700;font-size:15.5px;user-select:none;}
.hub-box-hd:focus-visible{outline:2px solid var(--hub-teal2);outline-offset:-2px;}
.hub-box-hd .hub-chev{transition:transform .15s;width:14px;text-align:center;}
.hub-box.hub-closed>.hub-box-hd .hub-chev{transform:rotate(-90deg);}
.hub-box-sum{margin-left:auto;font-weight:400;font-size:12.5px;opacity:.85;max-width:58%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}
.hub-box-bd{padding:14px;display:grid;gap:12px;}
.hub-box.hub-closed>.hub-box-bd{display:none;}
.hub-row{border:1px solid #C9DCDA;border-radius:8px;padding:10px 12px 4px;}
.hub-row-t{font-size:12.5px;font-weight:700;color:#00635D;margin:0 0 8px;}
.hub-sub{border:1px solid #C9DCDA;border-left:4px solid var(--hub-teal);border-radius:0;padding:10px 12px;background:#F7FAF9;}
.hub-sub-hd{display:flex;align-items:center;gap:8px;font-size:14px;font-weight:700;color:var(--hub-ink);cursor:pointer;user-select:none;}
.hub-sub-hd .hub-chev{transition:transform .15s;width:12px;text-align:center;}
.hub-sub.hub-closed>.hub-sub-hd .hub-chev{transform:rotate(-90deg);}
.hub-sub-bd{margin-top:10px;}
.hub-sub.hub-closed>.hub-sub-bd{display:none;}
.hub-g2,.hub-g3,.hub-g4{display:grid;gap:12px;align-items:end;}
.hub-g2{grid-template-columns:repeat(2,minmax(0,1fr));}
.hub-g3{grid-template-columns:repeat(3,minmax(0,1fr));}
.hub-g4{grid-template-columns:repeat(4,minmax(0,1fr));}
.hub-span2{grid-column:span 2;} .hub-span3{grid-column:span 3;} .hub-span4{grid-column:1 / -1;}
@media (max-width:900px){.hub-g3,.hub-g4{grid-template-columns:repeat(2,minmax(0,1fr));}}
@media (max-width:560px){.hub-g2,.hub-g3,.hub-g4{grid-template-columns:minmax(0,1fr);} .hub-span2,.hub-span3{grid-column:auto;}}
.hub-std .hub-g2>*>.form-group,.hub-std .hub-g3>*>.form-group,.hub-std .hub-g4>*>.form-group,
.hub-std .hub-g2>.form-group,.hub-std .hub-g3>.form-group,.hub-std .hub-g4>.form-group{margin-bottom:4px;width:100% !important;}
.hub-std .hub-g4 .form-group.shiny-input-container:not(:has(> .checkbox)){width:100% !important;}
.hub-opts .hub-incl{display:flex;gap:16px;flex-wrap:nowrap;align-items:center;min-height:34px;}
.hub-opts .hub-incl .checkbox{margin:0;}
.hub-opts .hub-incl .form-group{margin:0 !important;width:auto !important;}
.hub-std .control-label{font-size:13px;font-weight:700;color:var(--hub-ink);}
.hub-note{font-size:12px;color:var(--hub-muted);margin:0;}
.hub-info{border:1px solid var(--hub-teal2);background:#F4FAF9;border-radius:8px;padding:9px 13px;font-size:13px;color:#00635D;line-height:1.5;}
.hub-strip{border:2px solid var(--hub-teal2);border-radius:8px;padding:8px 12px 2px;background:#F4FAF9;}
.hub-strip .checkbox,.hub-strip .radio{margin-top:4px;}
.hub-btns{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px;align-items:stretch;}
.hub-btns>*{min-width:0;}
.hub-btns .btn{width:100% !important;height:100%;min-height:42px;white-space:normal;margin:0 !important;}
.hub-btns .bos-ds,.hub-btns .shiny-input-container{margin:0 !important;width:100% !important;}
@media (max-width:900px){.hub-btns{grid-template-columns:repeat(2,minmax(0,1fr));}}
.hub-opts .hub-cost{font-size:12px;color:var(--hub-ink);}
.hub-opts .irs{margin-top:-4px;}
.hub-std .box{margin-bottom:0;box-shadow:none;border:0;}
.hub-title-pick .selectize-input>.item{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:calc(100% - 24px);}
.hub-sub .bos-diagram-save>.bos-ds-title{display:none;}
.hub-kv{display:grid;grid-template-columns:170px minmax(0,1fr);gap:8px 14px;align-items:center;font-size:13px;color:#002C3C;}
.hub-kv-k{font-weight:700;}
.hub-kv-v{display:flex;flex-wrap:wrap;align-items:center;gap:4px 14px;}
.hub-kv-v .checkbox-inline,.hub-kv-v .radio-inline{margin:0 !important;}
.hub-kv-v .bos-std-folder{margin:0;}
.hub-kv-v .btn{margin:0;}
.hub-kv-v .form-group,.hub-kv-v .shiny-input-container{margin:0 !important;width:auto !important;}
.hub-kv-v .shiny-options-group{display:flex;flex-wrap:wrap;gap:4px 14px;}
/* 1.4.48: a canvas's own review / preview boxes inside the standard layout look like the other parts (flat, same header) */
.hub-std .canvas-embed .box{border:1px solid #C9DCDA;border-left:4px solid #008A82;border-radius:0;box-shadow:none;margin:0 0 12px;background:#F7FAF9;}
.hub-std .canvas-embed .box>.box-header{background:transparent !important;color:#002C3C !important;border:0;padding:10px 12px 4px;}
.hub-std .canvas-embed .box>.box-header .box-title{font-size:14px;font-weight:700;color:#002C3C !important;}
.hub-std .canvas-embed .box>.box-body{padding:4px 12px 12px;}
.hub-sub.bos-look-bar,.hub-sub.bos-std-bar{margin:0;padding:10px 12px;background:#F7FAF9;border:1px solid #C9DCDA;border-left:4px solid #008A82;border-radius:0;}
@media (max-width:700px){.hub-kv{grid-template-columns:minmax(0,1fr);}}
.hub-std .td-actions .row{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px;margin:0 0 8px;}
.hub-std .td-actions .row>[class*=col-]{width:auto;padding:0;float:none;}
.hub-std .td-actions .row>.col-sm-6{grid-column:span 2;}
"

HUB_STD_JS <- "
(function(){ if (window.__hubStd) return; window.__hubStd = true;
  function shown(el){ try { $(el).trigger('shown'); } catch(e){} try { window.dispatchEvent(new Event('resize')); } catch(e){} }
  function toggle(box){ var c = box.classList.toggle('hub-closed'); var h = box.querySelector(':scope>.hub-box-hd,:scope>.hub-sub-hd');
    if (h) h.setAttribute('aria-expanded', c ? 'false' : 'true'); if (!c) shown(box); }
  document.addEventListener('click', function(e){ var h = e.target.closest('.hub-box-hd,.hub-sub-hd'); if (!h) return;
    if (e.target.closest('a,button,input,select,label,.selectize-control')) return; toggle(h.parentNode); });
  document.addEventListener('keydown', function(e){ var h = e.target.closest && e.target.closest('.hub-box-hd,.hub-sub-hd');
    if (h && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); toggle(h.parentNode); } });
  // the header of a box shows what is chosen inside it (seen when it is collapsed)
  function val(id){ var el = document.getElementById(id); if (!el) return '';
    var cp = el.closest('.shiny-panel-conditional'); if (cp && cp.style.display === 'none') return '';   // another group's box
    if (el.tagName === 'SELECT') { var o = el.options[el.selectedIndex]; var t = o ? o.text : ''; return /^(\\+ Add New|\\()/.test(t) ? '' : t; }
    if (el.type === 'checkbox') return ''; return (el.value || '').trim(); }
  function sums(){ document.querySelectorAll('.hub-box[data-sum]').forEach(function(b){ var ids = (b.getAttribute('data-sum') || '').split(',').filter(Boolean);
    if (!ids.length) return; var s = b.querySelector(':scope>.hub-box-hd .hub-box-sum'); if (!s) return;
    var parts = ids.map(function(g){ return g.split('+').map(val).filter(Boolean).join(' / '); }).filter(Boolean);
    parts = parts.filter(function(x, i){ return parts.indexOf(x) === i; }); s.textContent = parts.join('  \\u00b7  '); });
    document.querySelectorAll('.hub-box[data-lines]').forEach(function(b){ var el = document.getElementById(b.getAttribute('data-lines')); var s = b.querySelector(':scope>.hub-box-hd .hub-box-sum');
      if (!el || !s) return; var n = el.value ? el.value.split('\\n').length : 0; s.textContent = n ? (n + (n === 1 ? ' line' : ' lines')) : 'empty'; }); }
  var tmr = null; function later(){ clearTimeout(tmr); tmr = setTimeout(sums, 150); }
  $(document).on('shiny:inputchanged shiny:value change input', later); $(document).on('shiny:connected', function(){ setTimeout(sums, 900); });
  setTimeout(sums, 1200); setInterval(sums, 2500);   // also after a group / kind switch shows other boxes
  // 1.4.55 (owner 26 Dec 2026): every setup box (Design group, File under, Content options and model) is OPEN when the app loads
  function openSetup(){ document.querySelectorAll('.hub-box[id$=box_setup].hub-closed').forEach(function(b){ b.classList.remove('hub-closed');
    var h = b.querySelector(':scope>.hub-box-hd'); if (h) h.setAttribute('aria-expanded', 'true'); shown(b); }); }
  openSetup(); $(document).on('shiny:connected', function(){ openSetup(); setTimeout(openSetup, 1500); setTimeout(openSetup, 4000); });
})();
"

hub_std_assets <- function() shiny::singleton(shiny::tags$head(shiny::tags$style(shiny::HTML(HUB_STD_CSS)), shiny::tags$script(shiny::HTML(HUB_STD_JS)),
  if (exists("hub_progress_css")) hub_progress_css()))   # 1.4.52: the progress bar replaces the turning circles

# A collapsible box. sum: input ids whose chosen value shows in the header ("a+b+c" joins them with " / ").
# lines: id of a text box whose line count shows in the header.
hub_box <- function(id, title, ..., open = TRUE, icon_name = NULL, sum = NULL, lines = NULL) {
  shiny::div(class = paste("hub-box", if (!open) "hub-closed"), id = id,
    `data-sum` = if (length(sum)) paste(sum, collapse = ",") else NULL, `data-lines` = lines,
    shiny::div(class = "hub-box-hd", role = "button", tabindex = "0", `aria-expanded` = if (open) "true" else "false",
      shiny::tags$i(class = "fa fa-chevron-down hub-chev", `aria-hidden` = "true"),
      if (!is.null(icon_name)) shiny::icon(icon_name), shiny::span(title), shiny::span(class = "hub-box-sum")),
    shiny::div(class = "hub-box-bd", ...))
}
# A collapsible part inside a box (Save text, Look, Browse stored rows ...)
hub_sub <- function(title, ..., open = TRUE, icon_name = NULL, note = NULL) {
  shiny::div(class = paste("hub-sub", if (!open) "hub-closed"),
    shiny::div(class = "hub-sub-hd", role = "button", tabindex = "0", `aria-expanded` = if (open) "true" else "false",
      shiny::tags$i(class = "fa fa-chevron-down hub-chev", `aria-hidden` = "true"), if (!is.null(icon_name)) shiny::icon(icon_name), shiny::span(title),
      if (!is.null(note)) shiny::span(class = "hub-note", style = "margin-left:auto;font-weight:400;", note)),
    shiny::div(class = "hub-sub-bd", ...))
}
# A numbered row inside the Setup box
hub_row <- function(title, ...) shiny::div(class = "hub-row", shiny::p(class = "hub-row-t", title), ...)
# Grid of n equal columns; hub_cell(..., span = 2) takes two
hub_grid <- function(..., cols = 4) shiny::div(class = paste0("hub-g", cols), ...)
hub_cell <- function(..., span = 1) shiny::div(class = if (span > 1) paste0("hub-span", span) else NULL, ...)
hub_note <- function(...) shiny::p(class = "hub-note", ...)
# 1.4.65 (as the phone 1.4.61): a box that fills only after a button press says what will appear in it. The line shows
# while the output inside is empty, and again whenever it is emptied.
hub_empty <- function(text, ...) {
  text <- gsub('"([^"]*)"', "\u201c\\1\u201d", text); text <- gsub('["\\]', "", text)   # quoted button names keep curly quotes
  shiny::div(class = "hub-empty", style = sprintf("--hub-empty:\"%s\"", text), ...)
}
hub_info <- function(...) shiny::div(class = "hub-info", ...)
# The tab's action buttons: one row, equal widths (4 a row; more wrap)
hub_btns <- function(...) shiny::div(class = "hub-btns", ...)

# Row 3 of the Setup box: the Content options of the tab (same input ids as hub_options_bar(), so the prompts read them
# as before), laid out on the 4-column grid: Model | Effort | Number of URLs | Include (LaTeX, source URL).
hub_options_grid <- function(mid, latex = TRUE, models = NULL) {
  bar <- hub_options_bar(mid, latex = latex)              # reuse its choices and its cost script
  js <- Filter(function(k) inherits(k, "shiny.tag") && identical(k$name, "script"), bar$children)
  mch <- c("App default (API settings)" = "")
  for (k in names(HUB_MODELS)) mch[sprintf("%s - %.2f credits", HUB_MODELS[[k]]$label, hub_credit(k))] <- k
  ech <- c("high (default)" = "", "low" = "low", "medium" = "medium", "high" = "high", "extra high" = "xhigh", "max" = "max")
  shiny::div(class = "hub-options-bar hub-opts", `data-hub-tab` = mid,
    hub_grid(
      shiny::selectInput(paste0("hubopt_model__", mid), "Model", choices = models %||% mch, selected = hub_default_model_for_tab(mid), width = "100%"),
      shiny::selectInput(paste0("hubopt_effort__", mid), "Effort", choices = ech, selected = "", width = "100%"),
      shiny::div(class = "hub-nsrc", shiny::sliderInput(paste0("hubopt_nsrc__", mid), "Number of URLs", min = 1, max = 8, value = 1, step = 1, ticks = TRUE, width = "100%")),
      shiny::div(class = "hub-incl-wrap", shiny::tags$label(class = "control-label", "Include"),
        shiny::div(class = "hub-incl",
          if (latex) shiny::checkboxInput(paste0("hubopt_latex__", mid), "LaTeX formulas", value = FALSE, width = "auto"),
          shiny::checkboxInput(paste0("hubopt_src__", mid), "Source URL", value = TRUE, width = "auto")))),
    hub_note(shiny::span(class = "hub-cost", ""), " \u00b7 ",
      if (latex) "Formulas appear under the diagram and in every saved format. " else "",
      "Sources are searched on the web, checked by the app and shown as Harvard references."),
    js)
}

# Level of detail (optional) + Include animation + Default speed, on one strip (same input ids as hub_anim_row()).
hub_anim_strip <- function(ns, detail = NULL) {
  mid <- sub("-.*$", "", ns("x"))
  shiny::div(class = "hub-strip hub-anim-row", `data-hub-tab` = mid,
    hub_grid(
      detail,
      shiny::checkboxInput(paste0("hubopt_anim__", mid), shiny::tagList(shiny::icon("play-circle"), " Include animation"), value = TRUE, width = "auto"),
      shinyWidgets::sliderTextInput(paste0("hubopt_speed__", mid), "Default speed", choices = c("0.25x", "0.5x", "1x", "2x"), selected = "1x", grid = TRUE, width = "100%"),
      hub_note("Saved with the diagram. It plays only when Play is pressed.")))
}

# The whole tab: assets + the boxes given (NULL boxes are skipped)
hub_std <- function(...) shiny::div(class = "hub-std", hub_std_assets(), ...)

# Tabs already in the standard layout: their Content options sit in their Setup box, so the tab gets no second bar
# on top (R/utils_nav.R nav_with_options). Grows as the tabs move over (1.4.47).
HUB_STD_TABS <- c("diagram_generator", "claude_diagrams", "app_diagram_recommender", "generate_summary", "generate_table", "maps_generate", "maps_edit", "generate_sankey", "generate_diagram", "generate_sixsigma", "canvas_generate", "business_consulting", "techdesign_arch", "techdesign_social", "techdesign_algorithm", "techdesign_editor", "techdesign_matrix", "techdesign_infographic",
                  "techdesign_ml", "techdesign_data", "techdesign_patterns",
                  "techdesign_soc_influence", "techdesign_soc_romantic", "techdesign_soc_business", "techdesign_soc_investors", "techdesign_soc_collab")
