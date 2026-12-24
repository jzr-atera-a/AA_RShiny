# modules/Mind Map/generate_mindmap.R
# ---- module --------------------------------------------------------------------------------------
# id:           generate_mindmap
# name:         Generate Mind Map
# icon:         sitemap
# description:  AI-powered generation of a new mind map (full hierarchical tree with optional cross-links)
# packages:     shiny, shinydashboard, shinyjs
# api_required: claude
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

generate_mindmap_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Mind Map Definition",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        p("Define a new mind map. The Editing Tool decides the exact tree shape - the root node represents ",
          "your Topic, every other node has exactly one primary parent (forming a clean hierarchy), ",
          "and nodes may optionally carry extra 'cross-links' to any other node in the map, including ",
          "nodes higher up the hierarchy."),

        fluidRow(
          column(6,
                 category_domain_topic_dropdown_ui(ns)
          ),
          column(6,
                 textInput(ns("map_title"), "Map Title:",
                           placeholder = "e.g., Cell Structure Overview")
          )
        ),

        textAreaInput(ns("request_description"), "Describe what the mind map should cover: *",
                      rows = 5, width = "100%",
                      placeholder = paste0(
                        "e.g., Create a mind map explaining the structure of a eukaryotic cell. ",
                        "The root is the cell itself. Major organelles (nucleus, mitochondria, ",
                        "endoplasmic reticulum, Golgi apparatus, ribosomes) branch from the root, ",
                        "each with 1-2 sub-points on their specific function. Add a cross-link between ",
                        "mitochondria and the ER noting their shared role in calcium signaling.")),

        hr(),
        h4("Generation Settings"),

        fluidRow(
          column(4,
                 numericInput(ns("max_nodes"), "Target Total Nodes (approx., soft):",
                              value = 12, min = 3, max = 60, step = 1)
          ),
          column(4,
                 numericInput(ns("max_depth"), "Max Depth (levels below root):",
                              value = 3, min = 1, max = 8, step = 1)
          ),
          column(4,
                 numericInput(ns("max_root_children"), "Max Subnodes of Main Topic (hard cap):",
                              value = 6, min = 2, max = 15, step = 1)
          )
        ),
        fluidRow(
          column(4,
                 numericInput(ns("max_children_per_node"), "Max Children per Lower Node (hard cap):",
                              value = 5, min = 1, max = 10, step = 1)
          ),
          column(4,
                 radioButtons(ns("include_latex"), "Include LaTeX in node content?",
                              choices = c("No (plain text only)" = "no", "Yes" = "yes"),
                              selected = "no")
          ),
          column(4,
                 sliderInput(ns("words_per_node"), "Max Words per Node:",
                            min = 20, max = 200, value = 40, step = 10)
          )
        ),
        p(style = "color: #7f8c8d; font-size: 12px;",
          "The two 'hard cap' fields are enforced as strict limits in the prompt sent to the Editing Tool - ",
          "'Target Total Nodes' remains a soft guideline since the exact count still depends on what ",
          "the topic naturally calls for."),

        hr(),

        fluidRow(
          column(4,
                 actionButton(ns("generate"), "Generate Mind Map", icon = icon("magic"),
                              class = "btn-primary btn-lg", style = "width: 100%;")
          ),
          column(4,
                 actionButton(ns("parse_and_upload"), "Parse & Preview, then Upload", icon = icon("cloud-upload-alt"),
                              class = "btn-success btn-lg", style = "width: 100%;")
          ),
          column(4,
                 text_save_ui(ns("save_text"), "Save text")
          )
        )
      )
    ),

    fluidRow(
      box(
        title = "Generated Mind Map (raw delimited text - editable)",
        status = "success",
        solidHeader = TRUE,
        width = 12,

        div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
            icon("spinner", class = "fa-spin fa-3x"),
            h4("Generating mind map...")),

        p(style = "color: #7f8c8d; font-size: 12px;",
          "This box is editable - fix a typo, delete a stray line, or tweak content by hand before ",
          "uploading. 'Parse & Upload Direct' and 'Download Text' always use whatever is CURRENTLY in ",
          "this box, not the original generation. Click 'Re-Parse & Update Preview' after editing to ",
          "refresh the Structure Preview below."),

        textAreaInput(ns("generated_text_edit"), NULL, rows = 18, width = "100%",
                      placeholder = "Generated mind map text will appear here after clicking 'Generate Mind Map' above."),

        actionButton(ns("reparse_preview"), "Re-Parse & Update Preview", icon = icon("sync"),
                    class = "btn-info", style = "width: 100%;"),

        br(), br(),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Structure Preview",
        status = "info",
        solidHeader = TRUE,
        width = 12,
        collapsible = TRUE,
        p("A quick outline preview before uploading. Check the Visualize Mind Map tab after uploading ",
          "for the full interactive tree."),
        htmlOutput(ns("preview_html"))
      )
    )
  )
}

# ==== Server =======================================================================================

generate_mindmap_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    cat_dom_topic <- setup_category_domain_topic_cascade(input, output, session, api_manager, "bq_get_mindmap_taxonomy_regular", "empty_mindmap_taxonomy", "state_trigger_mindmap")

    observeEvent(input$generate, {

      if (!api_manager$claude_authenticated) {
        showNotification("Please configure and save Editing Tool API credentials first!", type = "error", duration = 10)
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-exclamation-triangle"),
                   " Please configure Editing Tool API in the Editing Tool API Config tab first!")
        })
        return()
      }

      cdt <- cat_dom_topic()
      if (nchar(cdt$category) == 0 || nchar(cdt$domain) == 0 || nchar(cdt$topic) == 0) {
        showNotification("Please select or enter Category, Domain, and Topic!", type = "error")
        return()
      }

      if (tolower(cdt$category) == tolower(MESSAGE_HIERARCHY_CATEGORY)) {
        showNotification("'MessageHierarchy' is reserved for the Message Hierarchy tab - choose another category.", type = "error")
        return()
      }

      if (nchar(trimws(input$request_description)) == 0) {
        showNotification("Please describe what the mind map should cover!", type = "error")
        return()
      }

      map_title <- if (nchar(trimws(input$map_title)) > 0) trimws(input$map_title) else cdt$topic

      include_latex <- identical(input$include_latex, "yes")
      words_per_node <- input$words_per_node %||% 40
      max_nodes <- input$max_nodes %||% 12
      max_depth <- input$max_depth %||% 3
      max_root_children <- input$max_root_children %||% 6
      max_children_per_node <- input$max_children_per_node %||% 5

      dynamic_max_tokens <- estimate_mindmap_max_tokens(
        max_nodes = max_nodes, words_per_node = words_per_node, include_latex = include_latex
      )

      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "generated_text_edit", value = "")

      progress_msg <- reactiveVal("Initializing...")
      output$status <- renderUI({
        tags$div(class = "status-info",
                 tags$i(class = "fa fa-spinner fa-spin"),
                 " ", progress_msg())
      })

      prompt <- tryCatch({
        generate_mindmap_prompt(
          category = cdt$category, domain = cdt$domain, topic = cdt$topic, map_title = map_title,
          request_description = trimws(input$request_description),
          include_latex = include_latex, words_per_node = words_per_node,
          max_nodes = max_nodes, max_depth = max_depth,
          max_root_children = max_root_children, max_children_per_node = max_children_per_node
        )
      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"),
                   " Failed to build prompt: ", app_err_text(e))
        })
        NULL
      })

      if (is.null(prompt)) return()

      tryCatch({
        progress_msg("Building prompt...")
        Sys.sleep(0.2)
        progress_msg(sprintf("Sending request (budgeted ~%d tokens for ~%d nodes, %d words/node)...",
                             dynamic_max_tokens, max_nodes, words_per_node))

        response_text <- api_manager$call_claude(
          prompt = prompt, max_tokens = dynamic_max_tokens,
          progress_callback = function(msg) progress_msg(msg)
        )
        if (exists("hub_gate")) response_text <- hub_gate(response_text, "mindmap", prompt, function(pr) api_manager$call_claude(prompt = pr, max_tokens = dynamic_max_tokens), function(msg) progress_msg(msg))   # Hub R11

        was_truncated <- claude_incomplete(response_text)

        updateTextAreaInput(session, "generated_text_edit", value = response_text)
        gen_track_set(session, api_manager, response_text, prompt, response_text, get_text = function() isolate(input$generated_text_edit), set_text = function(t) updateTextAreaInput(session, "generated_text_edit", value = t))

        output$preview_html <- renderUI({
          render_mindmap_preview(response_text, max_root_children = max_root_children,
                                 max_children_per_node = max_children_per_node)
        })

        if (was_truncated) {
          output$status <- renderUI({
            tags$div(class = "status-error",
                     tags$i(class = "fa fa-exclamation-triangle"),
                     sprintf(" ⚠️ Response was CUT OFF - the Editing Tool hit the %d-token budget mid-generation. ",
                             dynamic_max_tokens),
                     "The last node in the text below is very likely incomplete and will be dropped ",
                     "automatically before upload (you'll see which one). ",
                     tags$strong("To get the full tree: "), "increase 'Target Total Nodes' and/or ",
                     "'Max Words per Node' to raise the budget, then regenerate - or just remove a few ",
                     "of the least important nodes by hand in the box below and upload what's there.")
          })
          showNotification("⚠️ Response was cut off by the token limit - see details above.",
                           type = "warning", duration = 12)
        } else {
          output$status <- renderUI({
            tags$div(class = "status-success",
                     tags$i(class = "fa fa-check-circle"),
                     sprintf(" ✓ Mind map generated! (%d characters)", nchar(response_text)))
          })
          showNotification("✓ Mind map generated!", type = "message")
        }

        shinyjs::hide("loading_spinner")

      }, error = function(e) {
        shinyjs::hide("loading_spinner")

        error_message <- app_err_text(e)
        suggestion <- ""
        if (grepl("timeout", error_message, ignore.case = TRUE)) {
          suggestion <- "💡 Try: Increase timeout in Editing Tool API Config"
        } else if (grepl("schannel|close_notify|peer|connection", error_message, ignore.case = TRUE)) {
          suggestion <- "💡 Try: Run Network Diagnostics in Editing Tool API Config, or a smaller node count first"
        } else if (grepl("401|authentication", error_message, ignore.case = TRUE)) {
          suggestion <- "💡 Try: Re-enter your API key in Editing Tool API Config"
        }

        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Generation Failed", tags$br(),
                   tags$strong("Error: "), tags$small(error_message),
                   if (nchar(suggestion) > 0) tagList(tags$br(), tags$br(), tags$span(style = "color: #f39c12;", suggestion)) else NULL)
        })

        showNotification(paste("Error:", error_message), type = "error", duration = 15)
      })
    })

    # Re-parse whatever is CURRENTLY in the editable text box (which may
    # have been hand-edited since generation) and refresh the Structure
    # Preview - deliberately manual/explicit rather than auto-reactive
    # on every keystroke, so a mid-edit partial paste never flashes
    # confusing errors while the user is still typing.
    observeEvent(input$reparse_preview, {
      if (nchar(trimws(input$generated_text_edit)) == 0) {
        showNotification("Nothing to re-parse - the text box is empty.", type = "warning")
        return()
      }

      output$preview_html <- renderUI({
        render_mindmap_preview(
          input$generated_text_edit,
          max_root_children = input$max_root_children %||% 6,
          max_children_per_node = input$max_children_per_node %||% 5
        )
      })

      showNotification("✓ Preview refreshed from current text box content.", type = "message")
    })

    bq_gate_observe(input, output, session, "parse_and_upload", source = function() input$generated_text_edit, suite = "mindmap", cut_text = function() gen_cut_text(session), handler = function() {

      if (!api_manager$bq_authenticated) {
        showNotification("Please authenticate with BigQuery first!", type = "error")
        return()
      }

      if (nchar(trimws(input$generated_text_edit)) == 0) {
        showNotification("No mind map to upload. Generate first.", type = "warning")
        return()
      }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Parsing and validating...")
      })

      tryCatch({
        parsed <- parse_mindmap_creation_text(input$generated_text_edit)

        # Auto-remove spurious empty/disconnected node blocks (e.g. a
        # stray trailing second "ROOT" node with no label/content/
        # children/cross-links) BEFORE validation, so an artifact the
        # user never asked for doesn't block an otherwise-good upload.
        pruned <- prune_empty_disconnected_nodes(parsed$nodes)
        parsed$nodes <- pruned$nodes

        validation <- validate_tree_structure(
          parsed$nodes,
          max_root_children = input$max_root_children %||% 6,
          max_children_per_node = input$max_children_per_node %||% 5
        )

        if (!validation$valid) {
          output$status <- renderUI({
            tagList(
              if (!is.null(parsed$truncated_node_id)) {
                tags$div(class = "status-warning",
                         tags$i(class = "fa fa-cut"),
                         sprintf(" Response appears TRUNCATED - node %s was incomplete (missing [parent_id]) and was dropped.",
                                 parsed$truncated_node_id))
              } else NULL,
              if (length(pruned$pruned_ids) > 0) {
                tags$div(class = "status-info",
                         tags$i(class = "fa fa-info-circle"),
                         sprintf(" Auto-removed %d empty/disconnected node(s) before validation: %s",
                                 length(pruned$pruned_ids), paste(pruned$pruned_ids, collapse = ", ")))
              } else NULL,
              tags$div(class = "status-error",
                       tags$i(class = "fa fa-times-circle"),
                       " The generated tree still has structural problems and was NOT uploaded:",
                       tags$ul(lapply(validation$issues, tags$li)))
            )
          })
          showNotification("Tree validation failed - see details above.", type = "error", duration = 10)
          return()
        }

        map_id <- generate_new_map_id(parsed$topic)

        upload_df <- parsed$nodes
        upload_df$change_type <- "create"
        upload_df$category <- parsed$category
        upload_df$domain <- parsed$domain
        upload_df$topic <- parsed$topic
        upload_df$map_id <- map_id
        upload_df$map_title <- parsed$map_title

        rows_uploaded <- api_manager$bq_insert_mindmap(upload_df, source = "claude")
        api_manager$trigger_state_update_mindmap()

        output$status <- renderUI({
          tagList(
            if (!is.null(parsed$truncated_node_id)) {
              tags$div(class = "status-warning",
                       tags$i(class = "fa fa-cut"),
                       sprintf(" Response appears TRUNCATED - node %s was incomplete (missing [parent_id]) and was dropped before upload. The uploaded map is missing this node.",
                               parsed$truncated_node_id))
            } else NULL,
            if (length(pruned$pruned_ids) > 0) {
              tags$div(class = "status-info",
                       tags$i(class = "fa fa-info-circle"),
                       sprintf(" Auto-removed %d empty/disconnected node(s) before upload: %s",
                               length(pruned$pruned_ids), paste(pruned$pruned_ids, collapse = ", ")))
            } else NULL,
            tags$div(class = "status-success",
                     tags$i(class = "fa fa-check-circle"),
                     sprintf(" Uploaded %d node(s) as a new map (map_id: %s). Check Visualize Mind Map to view it.",
                             rows_uploaded, map_id)),
            if (length(validation$warnings) > 0) {
              tags$div(class = "status-warning",
                       tags$i(class = "fa fa-exclamation-triangle"),
                       " Non-blocking warnings (uploaded anyway):",
                       tags$ul(lapply(validation$warnings, tags$li)))
            } else NULL
          )
        })

        showNotification(sprintf("✓ Uploaded %d node(s)!", rows_uploaded), type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    })

    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(input$generated_text_edit %||% "", collapse = "\n")
      save_text_spec(.t, "Mind map (generated)")
    }, drive = "bns")

    output$status <- renderUI({ tags$div() })
    output$preview_html <- renderUI({ tags$div(class = "status-info", "Generate a mind map above to see a preview here.") })

  })
}

# Compact outline preview shared style with the table app's card preview
render_mindmap_preview <- function(map_text, max_root_children = NULL, max_children_per_node = NULL) {
  parsed <- tryCatch(parse_mindmap_creation_text(map_text), error = function(e) NULL)

  if (is.null(parsed) || nrow(parsed$nodes) == 0) {
    return(tags$div(class = "status-warning", "Could not parse a preview - check the raw text format."))
  }

  pruned <- prune_empty_disconnected_nodes(parsed$nodes)
  parsed$nodes <- pruned$nodes

  validation <- validate_tree_structure(
    parsed$nodes, max_root_children = max_root_children, max_children_per_node = max_children_per_node
  )
  outline_text <- serialize_tree_for_prompt(parsed$nodes, max_words_per_node = 20)

  tagList(
    if (!is.null(parsed$truncated_node_id)) {
      tags$div(class = "status-warning",
               tags$i(class = "fa fa-cut"),
               sprintf(" Response appears TRUNCATED - node %s was incomplete (missing [parent_id]) and was dropped.",
                       parsed$truncated_node_id))
    } else NULL,
    tags$p(class = "flex-table-note",
           sprintf("Parsed %d node(s)%s. Category: %s | Domain: %s | Topic: %s",
                   nrow(parsed$nodes),
                   if (length(pruned$pruned_ids) > 0) sprintf(" (%d empty/disconnected node(s) auto-removed: %s)",
                                                              length(pruned$pruned_ids), paste(pruned$pruned_ids, collapse = ", ")) else "",
                   parsed$category, parsed$domain, parsed$topic)),
    if (!validation$valid) {
      tags$div(class = "status-error",
               tags$i(class = "fa fa-times-circle"),
               " Structural issues detected (upload will be BLOCKED until fixed): ",
               tags$ul(lapply(validation$issues, tags$li)))
    } else {
      tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"), " Tree structure looks valid.")
    },
    if (length(validation$warnings) > 0) {
      tags$div(class = "status-warning",
               tags$i(class = "fa fa-exclamation-triangle"),
               " Non-blocking warnings: ",
               tags$ul(lapply(validation$warnings, tags$li)))
    } else NULL,
    tags$div(class = "viz-card",
             tags$pre(style = "white-space: pre-wrap; font-family: 'Courier New', monospace; font-size: 0.85em;",
                      outline_text)),
    tags$script(HTML("if (typeof MathJax !== 'undefined') { MathJax.Hub.Queue(['Typeset', MathJax.Hub]); }"))
  )
}
