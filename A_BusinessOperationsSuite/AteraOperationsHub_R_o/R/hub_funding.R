# ============================================================================================================
# Funding & Projects > Application: Diagrams > Claude Diagrams (WP10). The diagram is built from the real application
# text (Project Details, Business Case, Team & Impact) and the reference file, returned with a title, cleaned of
# code fences, checked (one repair call) and drawn on the Hub theme.
# ============================================================================================================
HUB_FUND_FIELDS <- c("project_details-project_summary" = "Project summary", "project_details-public_description" = "Public description", "project_details-scope" = "Scope",
                     "business_case-problem_opportunity" = "Problem and opportunity", "business_case-cam_service" = "Service", "business_case-readiness" = "Readiness",
                     "business_case-feasibility" = "Feasibility", "business_case-commercialisation" = "Commercialisation", "team_impact-team_capability" = "Team capability",
                     "team_impact-finance_risk" = "Finance and risk", "team_impact-impact" = "Impact", "team_impact-costs_value" = "Costs and value")
hub_fund_context <- function(root_input) {
  v <- vapply(names(HUB_FUND_FIELDS), function(k) trimws(as.character(shiny::isolate(root_input[[k]]) %||% "")), "")
  data.frame(Section = unname(HUB_FUND_FIELDS), Content = unname(v), stringsAsFactors = FALSE)[nzchar(v), , drop = FALSE]
}
HUB_FUND_KIND <- c(flowchart = "Flowchart", timeline = "Timeline", org_chart = "Organisational Chart", mindmap = "Mind Map", architecture = "Architecture Diagram", data_viz = "Data Visualisation")
hub_fund_mermaid_kw <- c(flowchart = "flowchart TD", timeline = "gantt", org_chart = "flowchart TD", mindmap = "mindmap", architecture = "flowchart LR", data_viz = "xychart-beta")
hub_fund_prompt <- function(kind, fmt, instructions, ctx, ref_note = "") {
  ctx_txt <- if (nrow(ctx)) paste(sprintf("%s: %s", ctx$Section, substr(ctx$Content, 1, 1500)), collapse = "\n\n") else "(no application text entered yet)"
  spec <- switch(fmt,
    mermaid = paste0("Write Mermaid code starting with '", hub_fund_mermaid_kw[[kind]], "'. 12-30 nodes; every node label under 50 characters; use subgraphs for phases or work packages; ",
                     "label edges with what flows or depends; add classDef lines for status (done, active, risk) if useful. No init line and no styling of colours (the app applies the theme)."),
    svg = paste0("Write one standalone SVG with viewBox=\"0 0 1200 H\" (H fits the content), font-family 'Segoe UI', Arial; colours only from ", paste(unname(HUB_PAL), collapse = ", "),
                 " and ink ", HUB_INK, "; a title at the top; a legend if colours carry meaning; text never overlapping or outside its box (wrap with tspans)."),
    html = paste0("Write one self-contained HTML page (inline CSS, no external scripts), font 'Segoe UI', colours only from ", paste(unname(HUB_PAL), collapse = ", "), "; a title; responsive width; print-friendly."))
  # 1.4.59 (owner: diagrams must look like the real ones): the standard form of each kind
  form <- switch(kind,
    flowchart = "Standard flowchart (ISO 5807): one Start and one End in rounded (stadium) shapes, process steps as rectangles, every decision as a diamond with labelled Yes / No exits, top to bottom, no crossing lines.",
    timeline = paste0("A project Gantt chart as used in Innovate UK applications: one section per work package, each task as a bar with real start dates and durations from the application, ",
                      "milestones and deliverables as milestones (0 days), dependencies with 'after', the project start and end matching the application.",
                      if (fmt == "mermaid") " Use Mermaid gantt syntax: 'dateFormat YYYY-MM-DD', 'axisFormat %b %Y', 'section <work package>', tasks 'Name :id, 2027-01-04, 30d', milestones 'Name :milestone, m1, 2027-03-31, 0d'." else ""),
    org_chart = "Organisation / governance chart: top-down hierarchy, one box per role with the person's name and organisation, solid lines for reporting, dashed lines for advisory or steering roles, partner organisations grouped.",
    mindmap = "Mind map: the project's central idea in the middle, 4-7 main branches (themes), at most 3 levels, short phrases only.",
    architecture = "Architecture (C4 container style): left to right users / interfaces / services / data stores / external systems, databases as cylinders, each connection labelled with what flows and how (API, stream, file).",
    data_viz = "A chart with a title, labelled axes with units, the source of the numbers, and only figures from the application text (no invented data); bars for comparisons, lines for change over time.",
    "")
  paste0("You are preparing a ", HUB_FUND_KIND[[kind]], " for a UK grant / funding application.\n\nSTANDARD FORM: ", form, "\n\nAPPLICATION TEXT (use its real facts, dates, partners and numbers; invent nothing):\n", ctx_txt,
         if (nzchar(ref_note)) paste0("\n\nREFERENCE FILE (attached above or quoted here):\n", ref_note) else "",
         "\n\nWHAT THE DIAGRAM MUST SHOW:\n", instructions, "\n\nFORMAT: ", spec,
         "\n\nReply in exactly this form:\nTITLE: <a specific title, under 80 characters>\n```", fmt, "\n<the code>\n```\nNOTES: <one or two sentences on what the diagram shows and any gap in the application text>")
}
# 1.4.21 security: SVG and HTML written by a model (Claude or ChatGPT) can carry a script - for example from text in an
# uploaded reference file. An SVG is put straight into the app page, so it is cleaned first: no <script>, no event
# handlers (onload=...), no javascript: links, no embedded frames / objects / meta refresh. HTML diagrams are shown in a
# sandboxed frame instead (pa_preview_ui), where their own scripts run but cannot reach the app.
hub_safe_svg <- function(code) {
  x <- paste(as.character(code %||% ""), collapse = "\n")
  x <- gsub("(?is)<script\\b.*?</script\\s*>", "", x, perl = TRUE)
  x <- gsub("(?is)<script\\b[^>]*/?>", "", x, perl = TRUE)
  x <- gsub("(?is)<(iframe|object|embed|frame|frameset|applet|base|link|meta)\\b.*?(</\\1\\s*>|/?>)", "", x, perl = TRUE)
  x <- gsub("(?is)</(iframe|object|embed|frame|frameset|applet|script)\\s*>", "", x, perl = TRUE)
  x <- gsub("(?i)\\s+on[a-z]+\\s*=\\s*(\"[^\"]*\"|'[^']*'|[^\\s>/]+)", "", x, perl = TRUE)
  # links and sources whose value (quoted or not) starts with javascript: / vbscript: / data:text/html
  x <- gsub("(?i)((?:xlink:)?href|src|action|formaction)\\s*=\\s*(\"\\s*(?:javascript|vbscript|data:text/html)[^\"]*\"|'\\s*(?:javascript|vbscript|data:text/html)[^']*'|(?:javascript|vbscript|data:text/html)[^\\s>]*)",
            "\\1=\"#\"", x, perl = TRUE)
  x
}

hub_fund_clean <- function(reply, fmt) {
  r <- paste(as.character(reply), collapse = "\n")
  title <- trimws(sub("^TITLE:\\s*", "", regmatches(r, regexpr("(?m)^TITLE:[^\\n]*", r, perl = TRUE)))); title <- if (length(title)) title else ""
  notes <- trimws(sub("^NOTES:\\s*", "", regmatches(r, regexpr("(?s)NOTES:.*$", r, perl = TRUE)))); notes <- if (length(notes)) notes else ""
  code <- regmatches(r, regexpr("(?s)```[a-zA-Z]*\\s*\\n.*?```", r, perl = TRUE))
  code <- if (length(code)) sub("(?s)^```[a-zA-Z]*\\s*\\n", "", sub("```\\s*$", "", code), perl = TRUE) else gsub("(?s)(?m)^TITLE:[^\\n]*\\n|\\n(NOTES:|\\|\\|\\|).*$", "", r, perl = TRUE)   # 1.4.38: no code fence - the title and notes lines are not code
  if (fmt == "svg") { s <- regmatches(code, regexpr("(?s)<svg.*</svg>", code, perl = TRUE)); code <- hub_safe_svg(if (length(s)) s else code) }
  if (fmt == "mermaid") code <- gsub("(?m)^%%\\{init.*\\}%%\\s*$", "", code, perl = TRUE)
  list(title = title, notes = notes, code = trimws(code))
}
hub_fund_check <- function(code, fmt) {
  P <- character(0)
  if (!nzchar(code)) return("No code in the reply.")
  if (fmt == "svg") { if (!grepl("^\\s*<svg", code)) P <- c(P, "The reply must be one <svg> element.")
    ok <- tryCatch({ xml2::read_xml(code); TRUE }, error = function(e) FALSE); if (!ok) P <- c(P, "The SVG is not well-formed XML (unclosed or broken tags).") }
  if (fmt == "mermaid") { kw <- "^(flowchart|graph|timeline|mindmap|gantt|sequenceDiagram|classDiagram|xychart-beta|journey|quadrantChart|stateDiagram)"
    if (!grepl(kw, trimws(strsplit(code, "\n")[[1]][1]))) P <- c(P, "Mermaid code must start with a diagram keyword (e.g. flowchart TD).")
    if (grepl("```", code, fixed = TRUE)) P <- c(P, "Code fences inside the code.") }
  if (fmt == "html" && !grepl("<(div|table|svg|body)", code, ignore.case = TRUE)) P <- c(P, "The HTML has no visible content.")
  P
}
hub_fund_theme <- function(code, fmt) if (fmt != "mermaid") code else paste0(
  "%%{init: {'theme':'base','themeVariables':{'primaryColor':'", hub_tint(HUB_HINT[["accent_teal"]], 0.15), "','primaryBorderColor':'", HUB_HINT[["accent_teal"]],
  "','primaryTextColor':'", HUB_INK, "','lineColor':'", HUB_INK, "','secondaryColor':'", hub_tint(HUB_HINT[["accent_blue"]], 0.15), "','tertiaryColor':'", HUB_PANEL,
  "','fontFamily':'Arial, Helvetica, sans-serif','fontSize':'15px'},'flowchart':{'htmlLabels':false,'useMaxWidth':true}}}%%\n", code)
hub_fund_ref <- function(path, name) {
  if (is.null(path) || !file.exists(path)) return(list(blocks = list(), note = ""))
  e <- tolower(tools::file_ext(name))
  if (e %in% c("png", "jpg", "jpeg", "gif", "pdf")) { a <- hub_attach_blocks(path, name); return(list(blocks = a$blocks, note = paste(a$notes, collapse = "; "))) }
  txt <- if (e %in% c("txt", "csv", "md")) paste(readLines(path, warn = FALSE), collapse = "\n")
         else if (e == "docx") tryCatch({ d <- tempfile(); utils::unzip(path, "word/document.xml", exdir = d); x <- xml2::read_xml(file.path(d, "word/document.xml"))
           paste(xml2::xml_text(xml2::xml_find_all(x, "//*[local-name()='p']")), collapse = "\n") }, error = function(e) "") else ""
  list(blocks = list(), note = substr(txt, 1, 12000))
}
