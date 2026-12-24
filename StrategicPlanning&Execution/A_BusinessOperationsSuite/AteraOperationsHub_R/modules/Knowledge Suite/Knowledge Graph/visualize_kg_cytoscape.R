# modules/Knowledge Graph/visualize_kg_cytoscape.R
# ---- module --------------------------------------------------------------------------------------
# id:           visualize_kg_cytoscape
# name:         Visualize Graph (Cytoscape)
# label:        Cytoscape Visualization
# icon:         share-nodes
# description:  Interactive knowledge graph rendered with Cytoscape.js - nodes colored by entity type
# packages:     shiny, shinydashboard, jsonlite
# api_required: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

visualize_kg_cytoscape_ui <- function(id) {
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
                             icon = icon("share-nodes"), style = "width: 100%;")
          )
        ),

        hr(),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Network graph - Cytoscape (knowledge graph, or a mind map as a network)",
        status = "success",
        solidHeader = TRUE,
        width = 8,
        collapsible = TRUE,

        p(style = "color: #7f8c8d; font-size: 12px;",
          "Click a node to see its full description on the right. Drag a node to reposition it, drag the ",
          "background to pan, scroll/pinch to zoom. Node color = entity type, node size = number of ",
          "connections."),

        export_controls_ui(ns, ns("export_target"), "knowledge_graph_cytoscape"),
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
# Same underlying data (build_cytoscape_elements()) as the D3 tab, but
# rendered through Cytoscape.js instead - a library purpose-built for
# network graphs, with a more polished built-in interaction model
# (tap-to-select, box-select, etc.) at the cost of a less customizable
# rendering pipeline than hand-rolled D3. Uses Cytoscape core's
# built-in 'cose' force-directed layout only (see global.R for why no
# extra layout extensions are pulled in).

visualize_kg_cytoscape_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    loaded_entities <- reactiveVal(NULL)
    loaded_relationships <- reactiveVal(NULL)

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
    # Build and render the Cytoscape widget
    # ------------------------------------------------------------
    render_cytoscape_widget <- function() {
      entities_df <- loaded_entities()
      relationships_df <- loaded_relationships()
      req(entities_df)

      elements <- build_cytoscape_elements(entities_df, relationships_df)
      elements_json <- as.character(jsonlite::toJSON(elements, auto_unbox = TRUE, null = "null"))
      elements_json <- gsub("</script", "<\\/script", elements_json, fixed = TRUE)

      widget_id <- paste0("kgcy_", as.integer(Sys.time()), "_", sample(1000:9999, 1))
      shiny_input_id <- session$ns("node_selected")
      show_labels_js <- if (isTRUE(input$show_predicate_labels)) "true" else "false"

      js <- r"---(
(function() {
  var elements = __ELEMENTS_JSON__;
  var containerId = "__CONTAINER_ID__";
  var shinyInputId = "__SHINY_INPUT_ID__";
  var showLabels = __SHOW_LABELS__;

  var container = document.getElementById(containerId);
  if (!container) return;
  container.innerHTML = "";
  container.style.height = "620px";

  var palette = ["#008A82","#2E86C1","#8E44AD","#E67E22","#27AE60","#C0392B","#B7950B","#2C3E50","#16A085","#D35400","#5D6D7E","#A93226"];   // Hub tokens first
  var typeColor = new Map();
  var colorIdx = 0;
  elements.forEach(function(el) {
    if (el.data && el.data.type !== undefined && !typeColor.has(el.data.type)) {
      typeColor.set(el.data.type, palette[colorIdx % palette.length]);
      colorIdx++;
    }
  });

  var degree = new Map();
  elements.forEach(function(el) {
    if (el.data && el.data.source === undefined) degree.set(el.data.id, 0);
  });
  elements.forEach(function(el) {
    if (el.data && el.data.source !== undefined) {
      degree.set(el.data.source, (degree.get(el.data.source) || 0) + 1);
      degree.set(el.data.target, (degree.get(el.data.target) || 0) + 1);
    }
  });

  elements.forEach(function(el) {
    if (el.data && el.data.source === undefined) {
      el.data.color = typeColor.get(el.data.type) || "#008A82";
      el.data.nodeSize = 24 + Math.min(36, (degree.get(el.data.id) || 0) * 4);
    }
  });

  var cy = cytoscape({
    container: container,
    elements: elements,
    style: [
      {
        selector: "node",
        style: {
          "background-color": "data(color)",
          "label": "data(label)",
          "width": "data(nodeSize)",
          "height": "data(nodeSize)",
          "font-size": 13,
          "color": "#002C3C",
          "text-valign": "center",
          "text-halign": "right",
          "text-margin-x": 4,
          "text-outline-width": 2,
          "text-outline-color": "#ffffff",
          "border-width": 1.5,
          "border-color": "#ffffff"
        }
      },
      {
        selector: "edge",
        style: {
          "width": 1.5,
          "line-color": "#9FB3B8",
          "target-arrow-color": "#9FB3B8",
          "target-arrow-shape": "triangle",
          "curve-style": "bezier",
          "label": showLabels ? "data(predicate)" : "",
          "font-size": 10.5,
          "color": "#666666",
          "text-outline-width": 2,
          "text-outline-color": "#ffffff",
          "text-rotation": "autorotate"
        }
      },
      {
        selector: "node:selected",
        style: { "border-width": 3, "border-color": "#002C3C" }
      }
    ],
    layout: {
      name: "cose",
      animate: false,
      randomize: true,
      boundingBox: { x1: 0, y1: 0, w: (container.clientWidth || 1000), h: (container.clientHeight || 600) },   // keep the container's shape
      nodeDimensionsIncludeLabels: true,   // Hub (WP6): labels count as part of each node, so they do not overlap
      nodeRepulsion: function() { return 9000; },
      idealEdgeLength: function() { return 90; },
      edgeElasticity: function() { return 120; },
      gravity: 1.2,
      componentSpacing: 60,
      numIter: 2500
    },
    wheelSensitivity: 0.3
  });

  // 20 Dec 2026 (1.4.19): Untangle = circles and labels never overlap (www/js/bos_kg_live.js); saved files keep the layout
  function untangleNow() {
    if (!window.BosKG) return;
    var W = container.clientWidth || 900, H = container.clientHeight || 620;
    var ns = cy.nodes().map(function(n) { return { id: n.id(), label: n.data("label"), r: n.data("nodeSize") / 2, x: NaN, y: NaN }; });
    var ls = cy.edges().map(function(e) { return { source: e.data("source"), target: e.data("target") }; });
    window.BosKG.untangle(ns, ls, W, H, { fresh: true });
    cy.batch(function() { ns.forEach(function(n) { cy.getElementById(n.id).position({ x: n.x, y: n.y }); }); });
    cy.fit(undefined, 30);
  }
  var tools = document.createElement("div");
  tools.style.cssText = "display:flex;gap:8px;align-items:center;margin:0 0 6px;flex-wrap:wrap;";
  tools.setAttribute("data-html2canvas-ignore", "true");
  tools.innerHTML = '<button type="button" class="btn btn-success btn-sm kg-untangle"><i class="fa fa-wand-magic-sparkles fa-magic"></i> Untangle (no overlaps)</button>' +
    '<button type="button" class="btn btn-info btn-sm kg-fit"><i class="fa fa-expand"></i> Fit to view</button>' +
    '<span style="color:#5d6d75;font-size:12px;">Untangle spreads the nodes so circles and labels do not overlap; drag nodes to adjust; the saved files keep that layout.</span>';
  container.parentNode.insertBefore(tools, container);
  tools.querySelector(".kg-untangle").onclick = untangleNow;
  tools.querySelector(".kg-fit").onclick = function() { cy.fit(undefined, 30); };
  // Hub (WP6): no automatic untangle on start - the label-aware cose layout reads better; the button still untangles
  container.setAttribute("data-kg-live", "1");
  container.setAttribute("data-kg-ready", "1");
  container._kgState = function() {
    return { showLabels: showLabels, height: container.clientHeight || 620,
      nodes: cy.nodes().map(function(n) { var p = n.position(); return { id: n.id(), label: n.data("label"), type: n.data("type"), color: n.data("color"), r: n.data("nodeSize") / 2, x: p.x, y: p.y, desc: n.data("description") || "" }; }),
      links: cy.edges().map(function(e) { return { source: e.data("source"), target: e.data("target"), predicate: e.data("predicate") || "" }; }) };
  };

  cy.on("tap", "node", function(evt) {
    var d = evt.target.data();
    if (window.Shiny) Shiny.setInputValue(shinyInputId, d.id, {priority: "event"});
  });

  // ---- Legend ----
  var legend = document.createElement("div");
  legend.style.padding = "8px 4px 0 4px";
  legend.style.fontSize = "12px";
  typeColor.forEach(function(color, type) {
    var item = document.createElement("span");
    item.style.display = "inline-block";
    item.style.marginRight = "14px";
    item.style.marginBottom = "4px";
    var dot = document.createElement("span");
    dot.style.display = "inline-block";
    dot.style.width = "10px";
    dot.style.height = "10px";
    dot.style.borderRadius = "50%";
    dot.style.background = color;
    dot.style.marginRight = "4px";
    item.appendChild(dot);
    item.appendChild(document.createTextNode(type));
    legend.appendChild(item);
  });
  container.parentNode.insertBefore(legend, container.nextSibling);
})();
)---"

      js <- gsub("__ELEMENTS_JSON__", elements_json, js, fixed = TRUE)
      js <- gsub("__CONTAINER_ID__", widget_id, js, fixed = TRUE)
      js <- gsub("__SHINY_INPUT_ID__", shiny_input_id, js, fixed = TRUE)
      js <- gsub("__SHOW_LABELS__", show_labels_js, js, fixed = TRUE)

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

        render_cytoscape_widget()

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
      render_cytoscape_widget()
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
