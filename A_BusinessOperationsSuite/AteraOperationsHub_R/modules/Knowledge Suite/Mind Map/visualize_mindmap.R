# modules/Mind Map/visualize_mindmap.R
# ---- module --------------------------------------------------------------------------------------
# id:           visualize_mindmap
# name:         Visualize Mind Map
# icon:         project-diagram
# description:  Interactive collapsible mind map rendered with D3.js (tidy-tree layout), with cross-links, zoom/pan, and click-to-collapse
# packages:     shiny, shinydashboard, jsonlite
# api_required: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

visualize_mindmap_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Select a Mind Map - tree view",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        fluidRow(
          column(3, selectInput(ns("viz_category"), "Category: *", choices = NULL)),
          column(3, selectInput(ns("viz_domain"), "Domain: *", choices = NULL)),
          column(3, selectInput(ns("viz_topic"), "Topic: *", choices = NULL)),
          column(3, selectInput(ns("viz_map_id"), "Map Version: *", choices = NULL))
        ),

        fluidRow(
          column(6,
                 checkboxInput(ns("show_cross_links"), "Show cross-links (dashed orange edges)", value = TRUE)
          ),
          column(6,
                 actionButton(ns("load_map"), "Load Map", class = "btn-success btn-lg",
                             icon = icon("project-diagram"), style = "width: 100%;")
          )
        ),

        hr(),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Mind Map - tree view (central idea and branches)",
        status = "success",
        solidHeader = TRUE,
        width = 12,   # 1.4.49: the map gets the full width; Selected Node is below it, folded
        collapsible = TRUE,

        p(style = "color: #7f8c8d; font-size: 12px;",
          "Click a CIRCLE to collapse/expand that branch. Click a LABEL to see its full content in the ",
          "Selected Node box below the map. Scroll/pinch to zoom, drag the background to pan. Solid colored lines = primary ",
          "hierarchy (color = branch). Dashed orange lines = cross-links."),

        export_controls_ui(ns, ns("export_target"), "mind_map"),
        uiOutput(ns("network"))
      ),
    ),
    fluidRow(
      box(
        title = "Selected Node",
        status = "info",
        solidHeader = TRUE,
        width = 12,
        collapsible = TRUE,
        collapsed = TRUE,

        htmlOutput(ns("node_detail"))
      )
    )
  )
}

# ==== Server =======================================================================================

#
# Renders the mind map with D3.js directly (a "tidy tree" / collapsible
# tree layout, the same family of algorithm markmap itself uses) rather
# than vis.js's hierarchical layout, which does not reliably prevent
# overlap at deeper levels. D3's tree(nodeSize:) layout is a
# deterministic geometric algorithm - given enough vertical space per
# sibling slot, it MATHEMATICALLY guarantees no two nodes anywhere in
# the tree ever overlap, which is what was actually going wrong before.

# The viewer logic lives in a plain function so BOTH this tab and the
# Message Hierarchy tab can run it inside their own module scope. Only the
# taxonomy source differs: regular Mind Map hides the MessageHierarchy
# category, the Message Hierarchy tab shows only that category.
visualize_mindmap_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    mindmap_viewer_logic(input, output, session, api_manager, "bq_get_mindmap_taxonomy_regular")
  })
}

mindmap_viewer_logic <- function(input, output, session, api_manager,
                                  taxonomy_method = "bq_get_mindmap_taxonomy_regular") {
  local({

    loaded_nodes <- reactiveVal(NULL)  # current_tree_state()$nodes, with level computed
    # "Save, draw & export" (R/utils_upload_gate.R): loads the map just saved, as Load does
    auto_show_register(session, "mindmap", function(cap) {
      state <- api_manager$get_current_tree_state(as.character(cap$rows$map_id[1]))
      if (!nrow(state$nodes)) stop("The saved map has no nodes in BigQuery yet.")
      loaded_nodes(compute_node_levels(state$nodes)); render_d3_widget()
    })

    # ------------------------------------------------------------
    # Category -> Domain -> Topic -> Map Version cascade
    #
    # Uses observe() rather than observeEvent(input$viz_category, ...) at
    # every level: observeEvent isolates everything in its handler body
    # except the event expression itself, so a read of viz_taxonomy()
    # inside it is NOT a real dependency. That means if a map is uploaded
    # under a Category/Domain string that happens to already be selected
    # (e.g. reusing a Domain string under a different Category than
    # before), the dropdown's value never changes, the observer never
    # re-fires, and Topic/Map Version silently keep showing stale data.
    # observe() tracks every reactive read in its body, so it correctly
    # re-cascades whenever EITHER the taxonomy changes OR the relevant
    # parent selection changes.
    # ------------------------------------------------------------
    viz_taxonomy <- reactive({
      api_manager$state_trigger_mindmap()
      if (!api_manager$bq_authenticated) return(api_manager$empty_mindmap_taxonomy())
      tryCatch(api_manager[[taxonomy_method]](), error = function(e) api_manager$empty_mindmap_taxonomy())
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
        updateSelectInput(session, "viz_map_id", choices = c("(select a topic first)" = ""))
        return()
      }

      tryCatch({
        maps <- api_manager$bq_get_map_ids_for_topic(cat_val, dom_val, top_val)
        if (nrow(maps) == 0) {
          updateSelectInput(session, "viz_map_id", choices = c("(no maps found)" = ""))
        } else {
          labels <- sprintf("%s (%s)", maps$map_title, maps$map_id)
          current <- isolate(input$viz_map_id)
          choices <- setNames(maps$map_id, labels)
          selected <- if (!is.null(current) && current %in% maps$map_id) current else maps$map_id[1]
          updateSelectInput(session, "viz_map_id", choices = choices, selected = selected)
        }
      }, error = function(e) {
        updateSelectInput(session, "viz_map_id", choices = c("(error loading)" = ""))
      })
    })

    # ------------------------------------------------------------
    # Build and render the D3 widget from whatever is currently in
    # loaded_nodes() - shared by both "Load Map" and the cross-links
    # toggle, so toggling doesn't require re-querying BigQuery.
    # ------------------------------------------------------------
    render_d3_widget <- function() {
      nodes_df <- loaded_nodes()
      req(nodes_df)

      tree <- build_d3_tree(nodes_df)
      if (is.null(tree)) {
        output$network <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Could not build a tree - the current map does not have exactly one root node.")
        })
        return(invisible(NULL))
      }

      cross_links <- if (isTRUE(input$show_cross_links)) build_d3_cross_links(nodes_df) else list()

      tree_json <- as.character(jsonlite::toJSON(tree, auto_unbox = TRUE, null = "null"))
      cross_links_json <- as.character(jsonlite::toJSON(cross_links, auto_unbox = TRUE))

      # Defensive: a literal "</script" inside any node's content would
      # otherwise prematurely close our <script> tag in the browser's
      # HTML parser. Escaping the slash is a harmless, valid JS string
      # escape that neutralizes this without affecting the JSON value.
      tree_json <- gsub("</script", "<\\/script", tree_json, fixed = TRUE)
      cross_links_json <- gsub("</script", "<\\/script", cross_links_json, fixed = TRUE)

      widget_id <- paste0("mmviz_", as.integer(Sys.time()), "_", sample(1000:9999, 1))
      shiny_input_id <- session$ns("node_selected")

      js <- r"---(
(function() {
  var data = __TREE_JSON__;
  var crossLinks = __CROSSLINKS_JSON__;
  var containerId = "__CONTAINER_ID__";
  var shinyInputId = "__SHINY_INPUT_ID__";

  var container = document.getElementById(containerId);
  if (!container) return;
  container.innerHTML = "";

  var dx = 46;    // vertical (grows below to fit the longest leaf text, 1.4.48) spacing between sibling slots (room for a two-line leaf excerpt - Hub WP5)
  var dy = 250;   // horizontal spacing between depth levels
  var palette = ["#008A82","#2E86C1","#8E44AD","#E67E22","#27AE60","#C0392B","#B7950B","#2C3E50"];   // Hub tokens
  // 1.4.48 (owner, 25 Dec 2026): the leaf text is shown IN FULL, wrapped over as many lines as it needs - never cut with "..."
  function excerpt(t, n) { t = (t || "").replace(/\s+/g, " ").trim(); if (!t || /^n\/?a$/i.test(t)) return []; var w = t.split(" "), out = [], cur = "";
    for (var i = 0; i < w.length; i++) { if ((cur + " " + w[i]).trim().length > n) { if (cur.trim()) out.push(cur.trim()); cur = w[i]; } else cur += " " + w[i]; }
    if (cur.trim()) out.push(cur.trim()); return out; }

  var root = d3.hierarchy(data);
  // room for the longest leaf text (all of it), so nothing overlaps
  var maxLines = 2; root.leaves().forEach(function(l) { maxLines = Math.max(maxLines, excerpt(l.data.content, 52).length); });
  dx = Math.max(dx, 24 + 12 * maxLines);
  root.x0 = 0;
  root.y0 = 0;

  // Assign a branch color per top-level (depth-1) subtree, propagated
  // down to every descendant, so each major branch reads as one color -
  // same visual language as the markmap reference.
  var colorIdx = 0;
  root.each(function(d) {
    if (d.depth === 0) {
      d.branchColor = "#002C3C";
    } else if (d.depth === 1) {
      d.branchColor = palette[colorIdx % palette.length];
      colorIdx++;
    } else {
      var a = d;
      while (a.depth > 1) a = a.parent;
      d.branchColor = a.branchColor;
    }
  });

  var treeLayout = d3.tree().nodeSize([dx, dy]);

  var svg = d3.select(container).append("svg")
      .style("font", "13px sans-serif")
      .style("user-select", "none")
      .style("display", "block");

  var g = svg.append("g");

  var gLink = g.append("g")
      .attr("fill", "none")
      .attr("stroke-opacity", 0.75)
      .attr("stroke-width", 2);

  var gCrossLink = g.append("g")
      .attr("fill", "none")
      .attr("stroke", "#E67E22")
      .attr("stroke-opacity", 0.38)
      .attr("stroke-width", 1.1)
      .attr("stroke-dasharray", "3,4");

  var gNode = g.append("g")
      .attr("cursor", "pointer");

  var linkGen = d3.linkHorizontal().x(function(d) { return d.y; }).y(function(d) { return d.x; });
  var nodeById = new Map();

  function update(source) {
    var nodes = root.descendants();
    var links = root.links();

    treeLayout(root);

    var left = root, right = root;
    root.eachBefore(function(node) {
      if (node.x < left.x) left = node;
      if (node.x > right.x) right = node;
    });
    var maxDepth = 0;
    root.eachBefore(function(node) { if (node.depth > maxDepth) maxDepth = node.depth; });

    var height = right.x - left.x + dx * 3;
    var width = (maxDepth + 1) * dy + 340;   // 1.4.48: room for the full leaf text (52 characters a line)

    var lpad = 30 + 7.6 * String(root.data.label || "").length;   // the root label is drawn to the left of its circle
    width = width + lpad;
    svg.attr("viewBox", [-lpad, left.x - dx * 1.5, width, height]);
    svg.attr("width", width);
    svg.attr("height", Math.max(height, 200));
    container.style.height = Math.min(height, 650) + "px";

    nodeById.clear();
    nodes.forEach(function(d) { nodeById.set(d.data.id, d); });

    // ---- NODES ----
    var node = gNode.selectAll("g.mm-node").data(nodes, function(d) { return d.data.id; });

    var nodeEnter = node.enter().append("g")
        .attr("class", "mm-node")
        .attr("data-mm-id", function(d) { return d.data.id; })                       // 1.4.49 Play: the map opens node by node
        .attr("data-mm-parent", function(d) { return d.parent ? d.parent.data.id : ""; })
        .attr("transform", function() {
          return "translate(" + (source.y0 == null ? source.y : source.y0) + "," + (source.x0 == null ? source.x : source.x0) + ")";
        })
        .style("opacity", 0);

    nodeEnter.append("circle")
        .attr("r", 6)
        .attr("fill", function(d) { return d._children ? d.branchColor : "#fff"; })
        .attr("stroke", function(d) { return d.branchColor; })
        .attr("stroke-width", 2.5)
        .on("click", function(event, d) {
          event.stopPropagation();
          if (d.children) { d._children = d.children; d.children = null; }
          else if (d._children) { d.children = d._children; d._children = null; }
          else { return; } // leaf node, nothing to toggle
          update(d);
        });

    nodeEnter.append("text")
        .attr("dy", "0.32em")
        .attr("x", function(d) { return (d.children || d._children) ? -12 : 12; })
        .attr("text-anchor", function(d) { return (d.children || d._children) ? "end" : "start"; })
        .text(function(d) { return d.data.label; })
        .attr("fill", function(d) { return d.depth === 0 ? "#002C3C" : "#2c3e50"; })
        .style("font-weight", function(d) { return d.depth <= 1 ? "700" : "400"; })
        .style("paint-order", "stroke")
        .attr("stroke", "white")
        .attr("stroke-width", 3)
        .on("click", function(event, d) {
          event.stopPropagation();
          if (window.Shiny) Shiny.setInputValue(shinyInputId, d.data.id, {priority: "event"});
        });

    // leaf text: the node's whole content, in the saved picture too (1.4.48: no "..." cut)
    nodeEnter.filter(function(d) { return !(d.children || d._children); }).each(function(d) {
      var lines = excerpt(d.data.content, 52), t = d3.select(this).append("text").attr("class", "mm-excerpt").attr("x", 12).attr("y", 18)
        .attr("fill", "#4A5A63").style("font-size", "10.5px").style("paint-order", "stroke").attr("stroke", "white").attr("stroke-width", 3);
      lines.forEach(function(l, i) { t.append("tspan").attr("x", 12).attr("dy", i === 0 ? 0 : 12).text(l); });
    });
    nodeEnter.append("title").text(function(d) {
      return (d.children || d._children) ? "Click circle to collapse/expand" : (d.data.content || "");
    });

    var nodeMerge = node.merge(nodeEnter);
    nodeMerge.transition().duration(250)
        .attr("transform", function(d) { return "translate(" + d.y + "," + d.x + ")"; })
        .style("opacity", 1);

    nodeMerge.select("circle")
        .attr("fill", function(d) { return d._children ? d.branchColor : "#fff"; })
        .attr("r", function(d) { return (d._children || d.children) ? 7 : 5; })
        .attr("stroke", function(d) { return d.branchColor; });

    node.exit().transition().duration(250)
        .attr("transform", function() { return "translate(" + source.y + "," + source.x + ")"; })
        .style("opacity", 0)
        .remove();

    // ---- PRIMARY HIERARCHY LINKS ----
    var link = gLink.selectAll("path").data(links, function(d) { return d.target.data.id; });

    var linkEnter = link.enter().append("path")
        .attr("data-anim-flow", "1")                                                 // 1.4.37 Animate: ideas flow from the root outwards
        .attr("data-mm-s", function(d) { return d.source.data.id; })
        .attr("data-mm-t", function(d) { return d.target.data.id; })
        .attr("stroke", function(d) { return d.target.branchColor; })
        .attr("d", function() {
          var o = {x: source.x0 == null ? source.x : source.x0, y: source.y0 == null ? source.y : source.y0};
          return linkGen({source: o, target: o});
        });

    link.merge(linkEnter).transition().duration(250).attr("d", linkGen);

    link.exit().transition().duration(250)
        .attr("d", function() {
          var o = {x: source.x, y: source.y};
          return linkGen({source: o, target: o});
        })
        .remove();

    // ---- CROSS-LINKS (only where both endpoints are currently visible) ----
    var visibleCross = crossLinks.filter(function(cl) {
      return nodeById.has(cl.source) && nodeById.has(cl.target);
    });

    var cross = gCrossLink.selectAll("path").data(visibleCross, function(d) { return d.source + "->" + d.target; });
    cross.exit().remove();
    cross.enter().append("path").attr("data-mm-cross", "1").each(function(d) { d3.select(this).append("title").text(d.label || "related"); })
      .merge(cross)
        .attr("d", function(d) {
          var s = nodeById.get(d.source), t = nodeById.get(d.target);
          // 1.4.50 (owner 26 Dec 2026): two nodes on the same level were joined by a straight vertical line running
          // through every node between them. Now a curve bowing out to the left, in the free space before that level.
          if (Math.abs(s.y - t.y) < 1) {
            var bow = Math.min(dy * 0.45, 30 + Math.abs(t.x - s.x) * 0.25), x0 = s.y - 9;
            return "M" + x0 + "," + s.x + " C" + (x0 - bow) + "," + s.x + " " + (x0 - bow) + "," + t.x + " " + x0 + "," + t.x;
          }
          return linkGen({source: {x: s.x, y: s.y}, target: {x: t.x, y: t.y}});
        });

    root.eachBefore(function(d) { d.x0 = d.x; d.y0 = d.y; });
  }

  update(root);

  svg.call(d3.zoom().scaleExtent([0.3, 3]).on("zoom", function(event) {
    g.attr("transform", event.transform);
  }));
})();
)---"

      js <- gsub("__TREE_JSON__", tree_json, js, fixed = TRUE)
      js <- gsub("__CROSSLINKS_JSON__", cross_links_json, js, fixed = TRUE)
      js <- gsub("__CONTAINER_ID__", widget_id, js, fixed = TRUE)
      js <- gsub("__SHINY_INPUT_ID__", shiny_input_id, js, fixed = TRUE)

      output$network <- renderUI({
        export_capture_wrapper(session$ns, tags$div(
          tags$div(id = widget_id, style = "width:100%; overflow:auto; border-radius:8px; background:#fafcfc; min-height:200px;"),
          tags$script(HTML(js))
        ), nodes_df$map_title[1] %||% "mind_map", meta = nodes_df)
      })
    }

    # ------------------------------------------------------------
    # Load: query BigQuery, then render
    # ------------------------------------------------------------
    observeEvent(input$load_map, {

      if (!api_manager$bq_authenticated) {
        showNotification("Please authenticate with BigQuery first!", type = "error")
        return()
      }
      if (is.null(input$viz_map_id) || input$viz_map_id == "") {
        showNotification("Please select a map version to load!", type = "warning")
        return()
      }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Loading map...")
      })

      tryCatch({
        state <- api_manager$get_current_tree_state(input$viz_map_id)

        if (nrow(state$nodes) == 0) {
          output$status <- renderUI({
            tags$div(class = "status-warning", tags$i(class = "fa fa-exclamation-triangle"), " No nodes found for this map")
          })
          return()
        }

        nodes_with_levels <- compute_node_levels(state$nodes)
        loaded_nodes(nodes_with_levels)

        render_d3_widget()

        output$status <- renderUI({
          tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                   sprintf(" Loaded %d node(s)", nrow(state$nodes)))
        })

        output$node_detail <- renderUI({
          tags$div(class = "status-info", "Click a node's label to see its full content here.")
        })

        showNotification("✓ Map loaded!", type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    })

    # Toggle cross-links visibility without a full reload
    observeEvent(input$show_cross_links, {
      req(loaded_nodes())
      render_d3_widget()
    }, ignoreInit = TRUE)

    observeEvent(input$node_selected, {
      req(loaded_nodes())
      nodes_df <- loaded_nodes()

      if (is.null(input$node_selected)) {
        output$node_detail <- renderUI({
          tags$div(class = "status-info", "Click a node's label to see its full content here.")
        })
        return()
      }

      match_idx <- which(nodes_df$node_id == input$node_selected)
      if (length(match_idx) == 0) return()

      node <- nodes_df[match_idx[1], ]
      cross_links <- parse_cross_links(node$cross_links)

      output$node_detail <- renderUI({
        tagList(
          tags$div(class = "viz-card",
            tags$div(class = "chapter-title", node$node_label),
            tags$span(class = "section-tag", sprintf("Level %d", node$level)),
            if (node$parent_node_id != ROOT_MARKER) {
              tags$span(class = "section-tag", sprintf("Parent: %s", node$parent_node_id))
            } else {
              tags$span(class = "section-tag", "ROOT")
            },
            tags$div(class = "details-text", node$node_content),
            if (nrow(cross_links) > 0) {
              tags$div(style = "margin-top: 12px; padding: 8px; background: #fff3cd; border-radius: 6px;",
                       tags$strong("Cross-links: "),
                       tags$ul(lapply(seq_len(nrow(cross_links)), function(i) {
                         tags$li(sprintf("%s (%s)", cross_links$target_node_id[i], cross_links$relationship_label[i]))
                       })))
            } else NULL
          ),
          tags$script(HTML("if (typeof MathJax !== 'undefined') { MathJax.Hub.Queue(['Typeset', MathJax.Hub]); }"))
        )
      })
    })

    output$status <- renderUI({ tags$div() })
    output$network <- renderUI({
      tags$div(class = "status-info", "Select Category, Domain, Topic, and Map Version above, then click 'Load Map'.")
    })
    output$node_detail <- renderUI({ tags$div(class = "status-info", "Load a map above to get started.") })

  })
}
