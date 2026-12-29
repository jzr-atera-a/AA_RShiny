# modules/Knowledge Graph/visualize_kg_d3.R
# ---- module --------------------------------------------------------------------------------------
# id:           visualize_kg_d3
# name:         Visualize Graph (D3)
# label:        D3 Visualization
# icon:         circle-nodes
# description:  Interactive force-directed knowledge graph rendered with D3.js - nodes colored by entity type, sized by degree
# packages:     shiny, shinydashboard, jsonlite
# api_required: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

visualize_kg_d3_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Select a Knowledge Graph or a Mind Map to view",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        kgsrc_ui(ns),   # 1.4.23: Knowledge Graph or Mind Map
        fluidRow(
          column(3, selectInput(ns("viz_category"), "Category: *", choices = NULL)),
          column(3, selectInput(ns("viz_domain"), "Domain: *", choices = NULL)),
          column(3, selectInput(ns("viz_topic"), "Topic: *", choices = NULL)),
          column(3, selectInput(ns("viz_graph_id"), "Graph Version: *", choices = NULL))
        ),

        fluidRow(
          column(6,
                 checkboxInput(ns("show_predicate_labels"), "Show relationship (predicate) labels on edges", value = TRUE)
          ),
          column(6,
                 actionButton(ns("load_graph"), "Load Graph", class = "btn-success btn-lg",
                             icon = icon("circle-nodes"), style = "width: 100%;")
          )
        ),

        hr(),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Network graph - D3 force layout (knowledge graph, or a mind map as a network)",
        status = "success",
        solidHeader = TRUE,
        width = 8,
        collapsible = TRUE,

        p(style = "color: #7f8c8d; font-size: 12px;",
          "Click a node to see its full description on the right. Drag a node to reposition it, drag the ",
          "background to pan, scroll/pinch to zoom. Node color = entity type, node size = number of ",
          "connections."),

        export_controls_ui(ns, ns("export_target"), "knowledge_graph_d3"),
        uiOutput(ns("network"))
      ),
      box(
        title = "Selected Entity",
        status = "info",
        solidHeader = TRUE,
        width = 4,
        collapsible = TRUE,

        htmlOutput(ns("node_detail"))
      )
    )
  )
}

# ==== Server =======================================================================================

#
# Renders the knowledge graph with D3's force-directed layout
# (d3-force): nodes repel each other, edges pull connected ones
# together, settling into an organic equilibrium with no hierarchy
# assumption - the standard, correct tool for this shape of data
# (unlike a tree layout, which would be wrong here since a knowledge
# graph has no root).

visualize_kg_d3_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    loaded_entities <- reactiveVal(NULL)
    loaded_relationships <- reactiveVal(NULL)
    # "Save, draw & export" (R/utils_upload_gate.R): loads the graph just saved, as Load does
    auto_show_register(session, "kg", function(cap) {
      state <- api_manager$get_current_graph_state(as.character(cap$rows$graph_id[1]))
      if (!nrow(state$entities)) stop("The saved graph has no entities in BigQuery yet.")
      loaded_entities(state$entities); loaded_relationships(state$relationships); render_d3_widget()
    })

    # ------------------------------------------------------------
    # Category -> Domain -> Topic -> Graph Version cascade
    #
    # Uses observe() rather than observeEvent(input$viz_category, ...) at
    # every level: observeEvent isolates everything in its handler body
    # except the event expression itself, so a read of viz_taxonomy()
    # inside it is NOT a real dependency. That means if a graph is
    # uploaded under a Category/Domain string that happens to already be
    # selected (e.g. reusing a Domain string under a different Category
    # than before), the dropdown's value never changes, the observer never
    # re-fires, and Topic/Graph Version silently keep showing stale data.
    # observe() tracks every reactive read in its body, so it correctly
    # re-cascades whenever EITHER the taxonomy changes OR the relevant
    # parent selection changes.
    # ------------------------------------------------------------
    viz_taxonomy <- reactive({
      api_manager$state_trigger_kg()
      if (!api_manager$bq_authenticated) return(api_manager$empty_kg_taxonomy())
      tryCatch(kgsrc_taxonomy(api_manager, input), error = function(e) api_manager$empty_kg_taxonomy())
    })

    observe({
      tax <- viz_taxonomy()
      categories <- sort(unique(tax$category[nchar(trimws(tax$category)) > 0]))
      if (length(categories) == 0) {
        updateSelectInput(session, "viz_category", choices = c("(no categories yet)" = ""))
      } else {
        current <- isolate(input$viz_category)
        selected <- if (!is.null(current) && current %in% categories) current else categories[1]
        updateSelectInput(session, "viz_category", choices = setNames(categories, categories), selected = selected)
      }
    })

    observe({
      tax <- viz_taxonomy()
      cat_val <- input$viz_category
      if (is.null(cat_val) || cat_val == "") {
        updateSelectInput(session, "viz_domain", choices = c("(select a category first)" = ""))
        return()
      }
      domains <- sort(unique(tax$domain[tax$category == cat_val & nchar(trimws(tax$domain)) > 0]))
      if (length(domains) == 0) {
        updateSelectInput(session, "viz_domain", choices = c("(no domains found)" = ""))
      } else {
        current <- isolate(input$viz_domain)
        selected <- if (!is.null(current) && current %in% domains) current else domains[1]
        updateSelectInput(session, "viz_domain", choices = setNames(domains, domains), selected = selected)
      }
    })

    observe({
      tax <- viz_taxonomy()
      cat_val <- input$viz_category
      dom_val <- input$viz_domain
      if (is.null(cat_val) || is.null(dom_val) || cat_val == "" || dom_val == "") {
        updateSelectInput(session, "viz_topic", choices = c("(select a domain first)" = ""))
        return()
      }
      topics <- sort(unique(tax$topic[tax$category == cat_val &
                                       tax$domain == dom_val &
                                       nchar(trimws(tax$topic)) > 0]))
      if (length(topics) == 0) {
        updateSelectInput(session, "viz_topic", choices = c("(no topics found)" = ""))
      } else {
        current <- isolate(input$viz_topic)
        selected <- if (!is.null(current) && current %in% topics) current else topics[1]
        updateSelectInput(session, "viz_topic", choices = setNames(topics, topics), selected = selected)
      }
    })

    observe({
      tax <- viz_taxonomy()
      cat_val <- input$viz_category
      dom_val <- input$viz_domain
      top_val <- input$viz_topic
      if (!api_manager$bq_authenticated || is.null(cat_val) || is.null(dom_val) ||
          is.null(top_val) || cat_val == "" || dom_val == "" || top_val == "") {
        updateSelectInput(session, "viz_graph_id", choices = c("(select a topic first)" = ""))
        return()
      }

      tryCatch({
        graphs <- kgsrc_ids(api_manager, input, cat_val, dom_val, top_val)
        if (nrow(graphs) == 0) {
          updateSelectInput(session, "viz_graph_id", choices = c("(no graphs found)" = ""))
        } else {
          labels <- sprintf("%s (%s)", graphs$graph_title, graphs$graph_id)
          current <- isolate(input$viz_graph_id)
          choices <- setNames(graphs$graph_id, labels)
          selected <- if (!is.null(current) && current %in% graphs$graph_id) current else graphs$graph_id[1]
          updateSelectInput(session, "viz_graph_id", choices = choices, selected = selected)
        }
      }, error = function(e) {
        updateSelectInput(session, "viz_graph_id", choices = c("(error loading)" = ""))
      })
    })

    # ------------------------------------------------------------
    # Build and render the D3 force-directed widget
    # ------------------------------------------------------------
    render_d3_widget <- function() {
      entities_df <- loaded_entities()
      relationships_df <- loaded_relationships()
      req(entities_df)

      graph_data <- build_d3_graph_data(entities_df, relationships_df)

      nodes_json <- as.character(jsonlite::toJSON(graph_data$nodes, auto_unbox = TRUE, null = "null"))
      links_json <- as.character(jsonlite::toJSON(graph_data$links, auto_unbox = TRUE, null = "null"))
      nodes_json <- gsub("</script", "<\\/script", nodes_json, fixed = TRUE)
      links_json <- gsub("</script", "<\\/script", links_json, fixed = TRUE)

      widget_id <- paste0("kgd3_", as.integer(Sys.time()), "_", sample(1000:9999, 1))
      shiny_input_id <- session$ns("node_selected")
      show_labels_js <- if (isTRUE(input$show_predicate_labels)) "true" else "false"

      js <- r"---(
(function() {
  var nodesData = __NODES_JSON__;
  var linksData = __LINKS_JSON__;
  var containerId = "__CONTAINER_ID__";
  var shinyInputId = "__SHINY_INPUT_ID__";
  var showLabels = __SHOW_LABELS__;

  var container = document.getElementById(containerId);
  if (!container) return;
  container.innerHTML = "";

  var width = container.clientWidth || 900;
  var height = 620;
  var palette = ["#008A82","#2E86C1","#8E44AD","#E67E22","#27AE60","#C0392B","#B7950B","#2C3E50","#16A085","#D35400","#5D6D7E","#A93226"];   // Hub tokens first

  var typeColor = new Map();
  var colorIdx = 0;
  nodesData.forEach(function(n) {
    if (!typeColor.has(n.type)) { typeColor.set(n.type, palette[colorIdx % palette.length]); colorIdx++; }
  });

  var degree = new Map();
  nodesData.forEach(function(n) { degree.set(n.id, 0); });
  linksData.forEach(function(l) {
    degree.set(l.source, (degree.get(l.source) || 0) + 1);
    degree.set(l.target, (degree.get(l.target) || 0) + 1);
  });
  function radiusFor(d) { return 8 + Math.min(18, (degree.get(d.id) || 0) * 2); }

  var svg = d3.select(container).append("svg")
      .attr("viewBox", [0, 0, width, height])
      .style("width", "100%")
      .style("height", height + "px")
      .style("font", "12px sans-serif")
      .style("user-select", "none");

  var g = svg.append("g");

  var zoomB = d3.zoom().scaleExtent([0.2, 4]).on("zoom", function(event) {
    g.attr("transform", event.transform);
  });
  svg.call(zoomB);

  var linkForce = d3.forceLink(linksData).id(function(d) { return d.id; }).distance(130).strength(0.6);

  // 1.4.59: a mind map shown as a network keeps its shape - the central idea in the middle, each level on its own ring
  var RADIAL = __RADIAL__;
  if (RADIAL) {
    var idOf = function(x) { return (typeof x === "object" && x) ? x.id : x; };
    var inc = {}, adj = {}, depth = {}, q = [];
    linksData.forEach(function(l) { inc[idOf(l.target)] = 1; (adj[idOf(l.source)] = adj[idOf(l.source)] || []).push(idOf(l.target)); });
    nodesData.forEach(function(n) { if (!inc[n.id]) { depth[n.id] = 0; q.push(n.id); } });
    while (q.length) { var v = q.shift(); (adj[v] || []).forEach(function(c) { if (depth[c] === undefined) { depth[c] = depth[v] + 1; q.push(c); } }); }
    // radial tree: each subtree gets an angle range in proportion to its leaves, each level its own ring
    var kids = {}; var seenK = {};
    nodesData.forEach(function(n) { (adj[n.id] || []).forEach(function(c) { if (!seenK[c] && depth[c] === (depth[n.id] || 0) + 1) { seenK[c] = 1; (kids[n.id] = kids[n.id] || []).push(c); } }); });
    var leaves = {}; var cnt = function(v) { if (leaves[v] !== undefined) return leaves[v]; var k = kids[v] || []; leaves[v] = k.length ? k.reduce(function(a, c) { return a + cnt(c); }, 0) : 1; return leaves[v]; };
    var roots = nodesData.filter(function(n) { return !inc[n.id]; }).map(function(n) { return n.id; });
    var tot = roots.reduce(function(a, r) { return a + cnt(r); }, 0) || 1, ang = {}, a0 = 0;
    var assign = function(v, lo, hi) { ang[v] = (lo + hi) / 2; var k = kids[v] || [], t = cnt(v), x = lo; k.forEach(function(c) { var w = (hi - lo) * cnt(c) / t; assign(c, x, x + w); x += w; }); };
    roots.forEach(function(r) { var w = 2 * Math.PI * cnt(r) / tot; assign(r, a0, a0 + w); a0 += w; });
    var ring = Math.max(120, Math.min(width, height) / 2 / Math.max(1, Math.max.apply(null, Object.keys(depth).map(function(k) { return depth[k]; })) + 0.4));
    nodesData.forEach(function(n) { n.depth = depth[n.id] || 0; var a = ang[n.id] || 0, r = roots.length === 1 && n.depth === 0 ? 0 : (n.depth + (roots.length > 1 ? 0.5 : 0)) * ring;
      n.tx = width / 2 + r * Math.cos(a - Math.PI / 2); n.ty = height / 2 + r * Math.sin(a - Math.PI / 2); n.x = n.tx; n.y = n.ty; });
  }
  var simulation = d3.forceSimulation(nodesData)
      .force("link", linkForce)
      .force("charge", d3.forceManyBody().strength(RADIAL ? -220 : -320))
      .force("center", d3.forceCenter(width / 2, height / 2))
      .force("collide", d3.forceCollide().radius(function(d) { return radiusFor(d) + 14; }));
  if (RADIAL) simulation.force("tx", d3.forceX(function(d) { return d.tx; }).strength(0.9)).force("ty", d3.forceY(function(d) { return d.ty; }).strength(0.9)).force("center", null);

  var link = g.append("g")
      .attr("stroke", "#999")
      .attr("stroke-opacity", 0.6)
    .selectAll("line")
    .data(linksData)
    .join("line")
      .attr("stroke-width", 1.5)
      .attr("marker-end", "url(#kg-arrow)");

  svg.append("defs").append("marker")
      .attr("id", "kg-arrow")
      .attr("viewBox", "0 -5 10 10")
      .attr("refX", 22)
      .attr("refY", 0)
      .attr("markerWidth", 6)
      .attr("markerHeight", 6)
      .attr("orient", "auto")
    .append("path")
      .attr("d", "M0,-5L10,0L0,5")
      .attr("fill", "#999");

  var linkLabel = g.append("g")
    .selectAll("text")
    .data(showLabels ? linksData : [])
    .join("text")
      .text(function(d) { return d.predicate; })
      .attr("fill", "#666")
      .attr("font-size", 10)
      .style("paint-order", "stroke")
      .attr("stroke", "white")
      .attr("stroke-width", 3);

  var node = g.append("g")
    .selectAll("circle")
    .data(nodesData)
    .join("circle")
      .attr("r", radiusFor)
      .attr("fill", function(d) { return typeColor.get(d.type); })
      .attr("stroke", "#fff")
      .attr("stroke-width", 1.5)
      .attr("cursor", "pointer")
      .on("click", function(event, d) {
        event.stopPropagation();
        if (window.Shiny) Shiny.setInputValue(shinyInputId, d.id, {priority: "event"});
      })
      .call(d3.drag()
        .on("start", function(event, d) {
          if (!event.active) simulation.alphaTarget(0.3).restart();
          d.fx = d.x; d.fy = d.y;
        })
        .on("drag", function(event, d) { d.fx = event.x; d.fy = event.y; })
        .on("end", function(event, d) {
          if (!event.active) simulation.alphaTarget(0);
          d.fx = null; d.fy = null;
        }));

  node.append("title").text(function(d) { return d.label + " (" + d.type + ")"; });

  var label = g.append("g")
    .selectAll("text")
    .data(nodesData)
    .join("text")
      .text(function(d) { return d.label; })
      .attr("font-size", 11)
      .attr("dx", function(d) { return radiusFor(d) + 4; })
      .attr("dy", 4)
      .attr("fill", "#2c3e50")
      .style("paint-order", "stroke")
      .attr("stroke", "white")
      .attr("stroke-width", 3)
      .attr("pointer-events", "none");

  function ticked() {
    link
      .attr("x1", function(d) { return d.source.x; })
      .attr("y1", function(d) { return d.source.y; })
      .attr("x2", function(d) { return d.target.x; })
      .attr("y2", function(d) { return d.target.y; });

    linkLabel
      .attr("x", function(d) { return (d.source.x + d.target.x) / 2; })
      .attr("y", function(d) { return (d.source.y + d.target.y) / 2; });

    node
      .attr("cx", function(d) { return d.x; })
      .attr("cy", function(d) { return d.y; });

    label
      .attr("x", function(d) { return d.x; })
      .attr("y", function(d) { return d.y; });
  }
  simulation.on("tick", ticked);

  // 20 Dec 2026 (1.4.19): Untangle = a layout where circles and labels do not overlap (www/js/bos_kg_live.js); the
  // nodes are pinned there, so the saved PNG / PDF / SVG show it, and the saved HTML rebuilds it (container._kgState).
  function fitView() {
    var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    nodesData.forEach(function(n) { var r = radiusFor(n), lw = String(n.label || "").length * 6.2; x0 = Math.min(x0, n.x - r); x1 = Math.max(x1, n.x + r + 4 + lw); y0 = Math.min(y0, n.y - r - 6); y1 = Math.max(y1, n.y + r + 6); });
    var k = Math.min(2, width / (x1 - x0 + 40), height / (y1 - y0 + 40));
    svg.call(zoomB.transform, d3.zoomIdentity.translate((width - (x0 + x1) * k) / 2, (height - (y0 + y1) * k) / 2).scale(k));
  }
  // Layout modes (1.4.19b): Floating (D3's own force layout, the default: drag a node and its linked neighbours follow),
  // Floating - no overlaps (the same, plus a collision force sized to each label), Pinned (every node frozen where it is,
  // for a hand-made layout to save). "Untangle" spreads the nodes without overlaps and leaves them floating unless
  // the mode is Pinned. Dropped nodes are released again unless the mode is Pinned.
  var mode = "spread";   // Hub (WP6): labels never overlap by default; Floating and Pinned stay available
  function labelR(d) { return radiusFor(d) + 6 + String(d.label || "").length * 3.3; }
  function applyMode() {
    if (mode === "pinned") { simulation.stop(); nodesData.forEach(function(n) { n.fx = n.x; n.fy = n.y; }); return; }
    nodesData.forEach(function(n) { n.fx = null; n.fy = null; });
    simulation.force("collide", d3.forceCollide().radius(mode === "spread" ? labelR : function(d) { return radiusFor(d) + 14; }).strength(mode === "spread" ? 1 : 0.7).iterations(mode === "spread" ? 3 : 1));
    simulation.force("charge", d3.forceManyBody().strength(mode === "spread" ? -520 : -320));
    linkForce.distance(mode === "spread" ? 170 : 130);
    simulation.alpha(0.5).restart();
  }
  function untangleNow() {
    if (!window.BosKG) return;
    simulation.stop();
    nodesData.forEach(function(n) { n.r = radiusFor(n); n.fx = null; n.fy = null; });
    window.BosKG.untangle(nodesData, linksData.map(function(l) { return { source: l.source.id || l.source, target: l.target.id || l.target }; }), width, height, { fresh: false });
    if (mode === "float") { mode = "spread"; var sel = tools.querySelector(".kg-mode"); if (sel) sel.value = "spread"; }
    nodesData.forEach(function(n) { n.vx = 0; n.vy = 0; });
    ticked(); fitView();
    if (mode === "pinned") { nodesData.forEach(function(n) { n.fx = n.x; n.fy = n.y; }); }
    else { applyMode(); simulation.alpha(0.15).restart(); }
  }
  var tools = document.createElement("div");
  tools.style.cssText = "display:flex;gap:8px;align-items:center;margin:0 0 6px;flex-wrap:wrap;";
  tools.setAttribute("data-html2canvas-ignore", "true");
  tools.innerHTML = '<label style="margin:0;font-weight:600;font-size:12px;color:#002C3C;">Layout: <select class="kg-mode" style="margin-left:4px;padding:3px 6px;border-radius:5px;border:1px solid #b8cfcf;">' +
      '<option value="float">Floating (D3 force)</option><option value="spread" selected>Floating - no overlaps</option><option value="pinned">Pinned (freeze)</option></select></label>' +
    '<button type="button" class="btn btn-success btn-sm kg-untangle"><i class="fa fa-wand-magic-sparkles fa-magic"></i> Untangle (no overlaps)</button>' +
    '<button type="button" class="btn btn-info btn-sm kg-fit"><i class="fa fa-expand"></i> Fit to view</button>' +
    '<button type="button" class="btn btn-default btn-sm kg-shake"><i class="fa fa-wind"></i> Re-run forces</button>' +
    '<span style="color:#5d6d75;font-size:12px;">Floating: drag a node and its neighbours follow. Pinned: nodes stay exactly where you put them (what gets saved).</span>';
  container.insertBefore(tools, container.firstChild);
  tools.querySelector(".kg-mode").onchange = function() { mode = this.value; applyMode(); };
  applyMode();   // start in the no-overlap layout
  tools.querySelector(".kg-untangle").onclick = untangleNow;
  tools.querySelector(".kg-fit").onclick = fitView;
  tools.querySelector(".kg-shake").onclick = function() { if (mode === "pinned") { mode = "spread"; tools.querySelector(".kg-mode").value = "spread"; } applyMode(); simulation.alpha(0.9).restart(); };
  // drag: Floating modes release the node on drop (the classic D3 behaviour); Pinned keeps it where it was dropped
  node.call(d3.drag()
    .on("start", function(event, d) { if (!event.active && mode !== "pinned") simulation.alphaTarget(0.3).restart(); d.fx = d.x; d.fy = d.y; })
    .on("drag", function(event, d) { d.fx = event.x; d.fy = event.y; if (mode === "pinned") { d.x = event.x; d.y = event.y; ticked(); } })
    .on("end", function(event, d) { if (!event.active) simulation.alphaTarget(0); if (mode !== "pinned") { d.fx = null; d.fy = null; } }));
  container.setAttribute("data-kg-live", "1");
  container.setAttribute("data-kg-ready", "0");
  container._kgState = function() {
    return { showLabels: showLabels, height: height,
      nodes: nodesData.map(function(n) { return { id: n.id, label: n.label, type: n.type, color: typeColor.get(n.type), r: radiusFor(n), x: n.x, y: n.y, desc: n.description || "" }; }),
      links: linksData.map(function(l) { return { source: l.source.id || l.source, target: l.target.id || l.target, predicate: l.predicate || "" }; }) };
  };
  // the first layout settles, then is untangled once so the graph opens without overlaps
  // ready to save once the first layout has settled (Save, draw & export waits for this); no automatic untangle
  simulation.on("end.ready", function() { container.setAttribute("data-kg-ready", "1"); });
  setTimeout(function() { container.setAttribute("data-kg-ready", "1"); }, 12000);

  // ---- Legend ----
  var legend = d3.select(container).append("div")
      .style("padding", "8px 4px 0 4px")
      .style("font-size", "12px");
  typeColor.forEach(function(color, type) {
    var item = legend.append("span")
        .style("display", "inline-block")
        .style("margin-right", "14px")
        .style("margin-bottom", "4px");
    item.append("span")
        .style("display", "inline-block")
        .style("width", "10px")
        .style("height", "10px")
        .style("border-radius", "50%")
        .style("background", color)
        .style("margin-right", "4px");
    item.append("span").text(type);
  });
})();
)---"

      js <- gsub("__NODES_JSON__", nodes_json, js, fixed = TRUE)
      js <- gsub("__LINKS_JSON__", links_json, js, fixed = TRUE)
      js <- gsub("__CONTAINER_ID__", widget_id, js, fixed = TRUE)
      js <- gsub("__SHINY_INPUT_ID__", shiny_input_id, js, fixed = TRUE)
      js <- gsub("__SHOW_LABELS__", show_labels_js, js, fixed = TRUE)
      js <- gsub("__RADIAL__", if (isTRUE(tryCatch(kgsrc_is_map(input), error = function(e) FALSE))) "true" else "false", js, fixed = TRUE)   # 1.4.59

      output$network <- renderUI({
        export_capture_wrapper(session$ns, tags$div(
          tags$div(id = widget_id, style = "width:100%; border-radius:8px; background:#fafcfc;"),
          tags$script(HTML(js))
        ), entities_df$graph_title[1] %||% "knowledge_graph", meta = entities_df)
      })
    }

    observeEvent(input$load_graph, {

      if (!api_manager$bq_authenticated) {
        showNotification("Please authenticate with BigQuery first!", type = "error")
        return()
      }
      if (is.null(input$viz_graph_id) || input$viz_graph_id == "") {
        showNotification("Please select a graph version to load!", type = "warning")
        return()
      }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Loading graph...")
      })

      tryCatch({
        state <- kgsrc_state(api_manager, input, input$viz_graph_id)

        if (nrow(state$entities) == 0) {
          output$status <- renderUI({
            tags$div(class = "status-warning", tags$i(class = "fa fa-exclamation-triangle"), " No entities found for this graph")
          })
          return()
        }

        loaded_entities(state$entities)
        loaded_relationships(state$relationships)

        render_d3_widget()

        output$status <- renderUI({
          tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                   sprintf(" Loaded %d entit(y/ies), %d relationship(s)", nrow(state$entities), nrow(state$relationships)))
        })

        output$node_detail <- renderUI({
          tags$div(class = "status-info", "Click a node to see its full description here.")
        })

        showNotification("✓ Graph loaded!", type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    })

    observeEvent(input$show_predicate_labels, {
      req(loaded_entities())
      render_d3_widget()
    }, ignoreInit = TRUE)

    observeEvent(input$node_selected, {
      req(loaded_entities())
      entities_df <- loaded_entities()
      relationships_df <- loaded_relationships()

      if (is.null(input$node_selected)) {
        output$node_detail <- renderUI({
          tags$div(class = "status-info", "Click a node to see its full description here.")
        })
        return()
      }

      match_idx <- which(entities_df$entity_id == input$node_selected)
      if (length(match_idx) == 0) return()

      ent <- entities_df[match_idx[1], ]
      out_rels <- relationships_df[relationships_df$source_entity_id == ent$entity_id, ]
      in_rels <- relationships_df[relationships_df$target_entity_id == ent$entity_id, ]

      output$node_detail <- renderUI({
        tagList(
          tags$div(class = "viz-card",
            tags$div(class = "chapter-title", ent$entity_label),
            tags$span(class = "section-tag", ent$entity_type),
            tags$div(class = "details-text", ent$entity_description),
            if (nrow(out_rels) > 0) {
              tags$div(style = "margin-top: 12px; padding: 8px; background: #e8f5f4; border-radius: 6px;",
                       tags$strong("Outgoing relationships:"),
                       tags$ul(lapply(seq_len(nrow(out_rels)), function(i) {
                         tags$li(sprintf("--[%s]--> %s", out_rels$predicate[i], out_rels$target_entity_id[i]))
                       })))
            } else NULL,
            if (nrow(in_rels) > 0) {
              tags$div(style = "margin-top: 8px; padding: 8px; background: #fff3cd; border-radius: 6px;",
                       tags$strong("Incoming relationships:"),
                       tags$ul(lapply(seq_len(nrow(in_rels)), function(i) {
                         tags$li(sprintf("%s --[%s]-->", in_rels$source_entity_id[i], in_rels$predicate[i]))
                       })))
            } else NULL
          ),
          tags$script(HTML("if (typeof MathJax !== 'undefined') { MathJax.Hub.Queue(['Typeset', MathJax.Hub]); }"))
        )
      })
    })

    output$status <- renderUI({ tags$div() })
    output$network <- renderUI({
      tags$div(class = "status-info", "Select Category, Domain, Topic, and Graph Version above, then click 'Load Graph'.")
    })
    output$node_detail <- renderUI({ tags$div(class = "status-info", "Load a graph above to get started.") })

  })
}
