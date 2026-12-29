# modules/Communications/linkedin_post.R
# Communications > LinkedIn Post: write a post for the company LinkedIn page (by hand or with Claude), add saved
# material (pictures, or one PDF / PowerPoint as a document post), see how it will look, and publish it.
# The page sign-in is read from linkedin_cred.txt in the keys folder (R/utils_linkedin.R). Same as the phone app.

LI_IMAGE_EXT <- c("png", "jpg", "jpeg", "gif")
LI_DOC_EXT <- c("pdf", "pptx", "ppt", "docx", "doc")

linkedin_post_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(box(title = "LinkedIn Company Page", status = "primary", solidHeader = TRUE, width = 12,
      uiOutput(ns("cred_status")),
      actionButton(ns("cred_read"), "Read again", icon = icon("rotate")),
      actionButton(ns("cred_check"), "Check the token", icon = icon("user-check")),
      actionButton(ns("cred_create"), "Create linkedin_cred.txt", icon = icon("file-circle-plus")),
      actionButton(ns("cred_renew"), "Renew the token", icon = icon("arrows-rotate")),
      tags$details(style = "margin-top:8px", tags$summary("How to set up"),
        tags$ol(
          tags$li("developer.linkedin.com > My apps > Create app: link it to your company page and verify it from the page admin."),
          tags$li("In the app: Products > request \"Community Management API\" (posting for a company page needs it)."),
          tags$li("Auth > OAuth 2.0 tools > Create token: tick w_organization_social and r_organization_social, sign in as a page admin, copy the access token."),
          tags$li("Put it in linkedin_cred.txt in the keys folder (C:/111_SecA/_q_api): access_token=... and organization_id=<the number in linkedin.com/company/<number>/admin/>."),
          tags$li("Press \"Read again\", then \"Check the token\" (needs client_id and client_secret in the file too).")),
        tags$p(class = "help-block", "The token lasts 60 days. With refresh_token, client_id and client_secret in the file the app renews it by itself.")))),
    fluidRow(
      column(6,
        box(title = "Write the Post", status = "info", solidHeader = TRUE, width = 12,
          selectInput(ns("tone"), "Tone", c("Professional and clear", "Thought leadership (insight, an opinion)", "Announcement (news, launch)",
                                             "Educational (how-to, tips)", "Warm and personal")),
          textAreaInput(ns("topic"), "What is the post about? (for Claude)", rows = 3, width = "100%",
                        placeholder = "e.g. Our new comparison of ML models for price forecasting - invite readers to a free call"),
          actionButton(ns("write"), "Write 3 variants with Claude", icon = icon("wand-magic-sparkles"), class = "btn-info"),
          p(class = "help-block", "Claude reads the attached pictures and PDF, follows the brand voice (brand_voice.txt in the save folder's _hub_data) and scores each variant."),
          uiOutput(ns("variants")),
          br(),
          textAreaInput(ns("text"), "Post text", rows = 12, width = "100%"),
          uiOutput(ns("count")),
          uiOutput(ns("checks"))),
        box(title = "Material", status = "info", solidHeader = TRUE, width = 12,
          p(class = "help-block", "Pictures (PNG, JPG, GIF: one, or up to 20 as a gallery) or one document (PDF, PowerPoint, Word) that readers swipe through. ",
            "Save a visualisation as PNG or PDF with its Save bar first; it is then in the save folder."),
          shinyFiles::shinyFilesButton(ns("saved_files"), "Add saved files (save folder)", "Pictures or a document", multiple = TRUE, icon = icon("folder-open")),
          actionButton(ns("drive_files"), "Add from Google Drive", icon = icon("google-drive")),
          br(), br(),
          fileInput(ns("upload"), "Add other files", multiple = TRUE, accept = paste0(".", c(LI_IMAGE_EXT, LI_DOC_EXT))),
          uiOutput(ns("material")),
          uiOutput(ns("alt_ui")),
          textInput(ns("doc_title"), "Document title (shown on a document post)", width = "100%"))),
      column(6,
        box(title = "Preview (as it will look on LinkedIn)", status = "success", solidHeader = TRUE, width = 12,
          uiOutput(ns("preview")),
          p(class = "help-block", "LinkedIn crops and arranges pictures in the feed in its own way; the text, the order of the pictures and the document are as shown.")),
        box(title = "Publish", status = "primary", solidHeader = TRUE, width = 12,
          hub_outreach_options_ui(ns, "linkedin"),
          actionButton(ns("publish"), "Publish on the company page", icon = icon("linkedin"), class = "btn-primary", style = "background:#0A66C2"),
          uiOutput(ns("result")))))
  )
}

linkedin_post_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    cred <- reactiveVal(li_cred_read())
    files <- reactiveVal(data.frame(path = character(0), name = character(0), stringsAsFactors = FALSE))
    say <- function(cls, ...) output$result <- renderUI(tags$div(class = cls, style = "margin-top:8px;padding:8px", ...))
    cred_msg <- reactiveVal(NULL)

    output$cred_status <- renderUI({
      c0 <- cred(); m <- cred_msg()
      if (!is.null(m)) return(m)
      if (is.null(c0)) tags$div(class = "status-warning", sprintf("No %s in the keys folder (%s). Press \"Create linkedin_cred.txt\", fill it in, then \"Read again\".", LI_CRED_FILE, li_cred_path() %|li|% "not set"))
      else if (li_ready(c0)) tags$div(class = "status-success", sprintf("Company page: %s (organization %s).%s", c0$page_name %|li|% li_author(c0), c0$organization_id,
                                                                      if (!is.null(c0$expires_at)) paste(" Token valid until", c0$expires_at) else ""))
      else tags$div(class = "status-warning", sprintf("%s is missing access_token and / or organization_id.", LI_CRED_FILE))
    })
    observeEvent(input$cred_read, { cred_msg(NULL); cred(li_cred_read()) })
    observeEvent(input$cred_create, {
      p <- li_cred_path(); if (!nzchar(p)) return(showNotification("Set the keys folder first.", type = "error"))
      if (!file.exists(p)) writeLines(LI_CRED_TEMPLATE, p)
      showNotification(paste("Created", p, "- fill it in, then press Read again."), type = "message", duration = 8)
      cred(li_cred_read())
    })
    observeEvent(input$cred_check, {
      r <- tryCatch(li_check(cred() %||% list()), error = function(e) e)
      cred_msg(tags$div(class = if (inherits(r, "error")) "status-error" else "status-success", if (inherits(r, "error")) conditionMessage(r) else r))
    })
    observeEvent(input$cred_renew, {
      c0 <- cred() %||% list()
      if (!nzchar(c0$refresh_token %|li|% "") || !nzchar(c0$client_id %|li|% "")) return(showNotification("Renewing needs refresh_token, client_id and client_secret in linkedin_cred.txt.", type = "warning"))
      r <- tryCatch({ n <- li_refresh(c0); li_cred_write(n); "ok" }, error = function(e) e)
      if (inherits(r, "error")) cred_msg(tags$div(class = "status-error", conditionMessage(r))) else { cred_msg(NULL); cred(li_cred_read()) }
    })

    # ---- the text
    output$count <- renderUI(tags$small(style = if (nchar(input$text %||% "") > 3000) "color:#c0392b" else "color:#5b6475",
                                        sprintf("%d / 3,000 characters - the first ~210 show before \"see more\".", nchar(input$text %||% ""))))
    variants <- reactiveVal(list())
    observeEvent(input$write, {
      if (!nzchar(trimws(input$topic %||% "")) && !nrow(files())) return(showNotification("Say what the post is about, or add the material first.", type = "warning"))
      nid <- showNotification("Claude is reading the material and writing three variants...", duration = NULL)
      k <- kind(files()); att <- hub_attach_blocks(c(k$img$path, k$doc$path), c(k$img$name, k$doc$name))
      prompt <- hub_post_prompt((cred() %||% list())$page_name %|li|% "Atera Analytics Ltd", trimws(input$topic %||% ""), input$tone, att$notes, att$n_images)
      r <- tryCatch(api_manager$call_claude(prompt, max_tokens = 6000, attachments = if (length(att$blocks)) att$blocks else NULL), error = function(e) e)
      v <- if (inherits(r, "error")) list() else hub_post_parse(r$text)
      if (!inherits(r, "error") && !length(v)) {   # one repair call
        r2 <- tryCatch(api_manager$call_claude(paste0(prompt, "\n\nYour previous answer was not the JSON asked for. Return only the JSON."), max_tokens = 6000,
                                                attachments = if (length(att$blocks)) att$blocks else NULL), error = function(e) e)
        if (!inherits(r2, "error")) v <- hub_post_parse(r2$text)
      }
      removeNotification(nid)
      if (inherits(r, "error")) return(showNotification(conditionMessage(r), type = "error", duration = 10))
      if (!length(v)) return(showNotification("Claude's answer could not be read - write again.", type = "warning"))
      v <- v[order(-vapply(v, function(x) as.numeric(x$overall %||% 0), 0))]; variants(v); use_variant(1)
    })
    use_variant <- function(i) { v <- variants(); if (i > length(v)) return()
      updateTextAreaInput(session, "text", value = v[[i]]$text)
      a <- unlist(v[[i]]$alt_text %||% list()); for (j in seq_along(a)) updateTextInput(session, paste0("alt_", j), value = a[j]) }
    lapply(1:3, function(i) observeEvent(input[[paste0("use_", i)]], use_variant(i), ignoreInit = TRUE))
    output$variants <- renderUI({
      v <- variants(); if (!length(v)) return(NULL)
      tagList(lapply(seq_along(v), function(i) { x <- v[[i]]; sc <- unlist(x$scores %||% list())
        div(style = sprintf("border:1px solid %s;border-left:4px solid %s;border-radius:8px;padding:8px 10px;margin:6px 0;background:#fff", HUB_LINE, if (i == 1) HUB_HINT[["accent_teal"]] else HUB_LINE),
          div(style = "display:flex;justify-content:space-between;align-items:center", tags$b(sprintf("Variant %d: %s", i, x$angle %||% "")),
              tags$span(style = sprintf("background:%s;color:#fff;border-radius:10px;padding:1px 9px;font-weight:700", hub_heat(as.numeric(x$overall %||% 0))), sprintf("%s / 10", x$overall))),
          tags$div(style = "font-size:12px;color:#4A5A63;margin:3px 0", paste(sprintf("%s %s", names(sc), sc), collapse = " \u00b7 ")),
          tags$div(style = "font-size:12.5px;white-space:pre-wrap;max-height:90px;overflow:hidden", substr(x$text, 1, 300), if (nchar(x$text) > 300) "\u2026"),
          actionLink(ns(paste0("use_", i)), if (i == 1) "In the editor (highest score)" else "Use this variant")) }))
    })
    output$alt_ui <- renderUI({ k <- kind(files()); if (!nrow(k$img)) return(NULL)
      tagList(tags$b("Alt text for each picture (required, read by screen readers):"),
              lapply(seq_len(nrow(k$img)), function(j) textInput(ns(paste0("alt_", j)), k$img$name[j], value = isolate(input[[paste0("alt_", j)]]) %||% "", width = "100%"))) })
    alt_values <- function() { k <- kind(files()); vapply(seq_len(nrow(k$img)), function(j) trimws(input[[paste0("alt_", j)]] %||% ""), "") }
    output$checks <- renderUI({ txt <- input$text %||% ""; if (!nzchar(trimws(txt))) return(NULL)
      hub_post_checks_ui(hub_post_checks(txt, "linkedin_post", nrow(kind(files())$img), alt_values(), link_check = FALSE)) })

    # ---- the material
    add <- function(path, name) { d <- rbind(files(), data.frame(path = path, name = name, stringsAsFactors = FALSE)); files(d[!duplicated(d$path), , drop = FALSE]) }
    roots <- c("Save folder" = std_save_folder(TRUE), get_volume_roots())
    roots <- roots[vapply(roots, function(r) { dir.create(r, recursive = TRUE, showWarnings = FALSE); dir.exists(r) }, TRUE)]
    shinyFiles::shinyFileChoose(input, "saved_files", roots = roots, session = session, filetypes = c(LI_IMAGE_EXT, LI_DOC_EXT))
    observeEvent(input$saved_files, {
      f <- tryCatch(shinyFiles::parseFilePaths(roots, input$saved_files), error = function(e) NULL)
      if (!is.null(f) && nrow(f)) add(as.character(f$datapath), as.character(f$name))
    })
    observeEvent(input$upload, { u <- input$upload; add(u$datapath, u$name) })
    observeEvent(input$drive_files, {
      fl <- tryCatch(gd_session_client(session)$recent_files(), error = function(e) e)
      if (inherits(fl, "error")) return(showNotification(paste("Google Drive:", conditionMessage(fl)), type = "error", duration = 10))
      fl <- fl[tolower(tools::file_ext(fl$name)) %in% c(LI_IMAGE_EXT, LI_DOC_EXT), , drop = FALSE]
      if (!nrow(fl)) return(showNotification("No pictures or documents saved to Google Drive by the app yet.", type = "warning"))
      session$userData$li_drive <- fl
      showModal(modalDialog(title = "Pictures and documents on Google Drive", size = "l", easyClose = TRUE,
        checkboxGroupInput(ns("drive_pick"), NULL, choiceNames = fl$name, choiceValues = fl$id, width = "100%"),
        footer = tagList(modalButton("Cancel"), actionButton(ns("drive_ok"), "Add", class = "btn-primary"))))
    })
    observeEvent(input$drive_ok, {
      fl <- session$userData$li_drive; sel <- fl[fl$id %in% (input$drive_pick %||% character(0)), , drop = FALSE]; removeModal()
      g <- gd_session_client(session)
      for (i in seq_len(nrow(sel))) { f <- file.path(tempdir(), paste0("li_", sel$id[i], "_", sel$name[i])); writeBin(g$download(sel$id[i]), f); add(f, sel$name[i]) }
    })
    observeEvent(input$clear_files, files(files()[0, , drop = FALSE]))
    kind <- function(d) { e <- tolower(tools::file_ext(d$name)); list(img = d[e %in% LI_IMAGE_EXT, , drop = FALSE], doc = d[e %in% LI_DOC_EXT, , drop = FALSE], other = d[!e %in% c(LI_IMAGE_EXT, LI_DOC_EXT), , drop = FALSE]) }
    problem <- function() {
      k <- kind(files())
      if (nrow(k$doc) > 1) return("A LinkedIn post can carry one document: keep one PDF / PowerPoint, or use pictures.")
      if (nrow(k$doc) && nrow(k$img)) return("A post has either one document or pictures, not both.")
      if (nrow(k$img) > 20) return("At most 20 pictures in one post.")
      if (nrow(k$other)) return(paste("Only pictures and PDF / PowerPoint / Word documents can go in a post:", paste(k$other$name, collapse = ", ")))
      NULL
    }
    output$material <- renderUI({
      d <- files(); p <- problem()
      tagList(if (nrow(d)) tags$div(tags$b("Material: "), paste(d$name, collapse = ", "), " ", actionLink(ns("clear_files"), "(remove all)")),
              if (!is.null(p)) tags$div(class = "status-warning", style = "padding:6px;margin-top:6px", p))
    })

    # ---- preview (as LinkedIn shows a company post)
    thumb <- function(path) tryCatch({ im <- magick::image_scale(magick::image_read(path), "600x"); paste0("data:image/png;base64,", openssl::base64_encode(magick::image_write(im, format = "png"))) }, error = function(e) "")
    output$preview <- renderUI({
      c0 <- cred() %||% list(); txt <- trimws(input$text %||% ""); k <- kind(files())
      short <- if (nchar(txt) > 210) paste0(trimws(substr(txt, 1, 210)), "\u2026") else txt
      logo <- paste0("data:image/png;base64,", openssl::base64_encode(readBin("www/brand_logo_atera.png", "raw", file.size("www/brand_logo_atera.png"))))
      media <- if (nrow(k$doc)) tags$div(style = "background:#F3F2EF;padding:14px;display:flex;align-items:center;gap:12px",
                                         icon(if (tolower(tools::file_ext(k$doc$name[1])) == "pdf") "file-pdf" else "file-powerpoint", style = "font-size:40px;color:#0A66C2"),
                                         tags$div(tags$b(if (nzchar(input$doc_title %||% "")) input$doc_title else k$doc$name[1]), tags$br(),
                                                  tags$small(style = "color:#666", "Document - readers swipe through the pages in the feed")))
               else if (nrow(k$img) == 1) tags$img(src = thumb(k$img$path[1]), style = "width:100%;display:block")
               else if (nrow(k$img) > 1) tags$div(style = "display:grid;grid-template-columns:1fr 1fr;gap:2px",
                                                  lapply(seq_len(min(4, nrow(k$img))), function(i) tags$div(style = "position:relative;aspect-ratio:1/1;overflow:hidden",
                                                    tags$img(src = thumb(k$img$path[i]), style = "width:100%;height:100%;object-fit:cover"),
                                                    if (i == 4 && nrow(k$img) > 4) tags$div(style = "position:absolute;inset:0;background:rgba(0,0,0,.45);color:#fff;font-size:28px;display:flex;align-items:center;justify-content:center", paste0("+", nrow(k$img) - 4)))))
      tags$div(style = "max-width:555px;background:#fff;border:1px solid #ddd;border-radius:8px;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;color:rgba(0,0,0,.9)",
        tags$div(style = "display:flex;gap:8px;padding:12px 12px 6px",
          tags$img(src = logo, style = "width:48px;height:48px;object-fit:contain;border:1px solid #e0e0e0;padding:3px"),
          tags$div(tags$div(style = "font-weight:600", c0$page_name %|li|% "Atera Analytics Ltd"), tags$div(style = "font-size:12px;color:#666", "Company page"),
                   tags$div(style = "font-size:12px;color:#666", "Now \u2022 ", icon("earth-americas")))),
        tags$div(style = "padding:0 12px 8px;white-space:pre-wrap;font-size:14px;line-height:1.4", .noWS = c("after-begin", "before-end"),
                 if (nzchar(txt)) HTML(paste0(htmltools::htmlEscape(short), if (nchar(txt) > 210) "<span style=\"color:#666;font-weight:600\"> \u2026see more</span>" else ""))
                 else tags$span(style = "color:#999", "(the post text appears here)")),
        media,
        tags$div(style = "border-top:1px solid #e6e6e6;display:flex;justify-content:space-around;padding:8px;color:#666;font-size:13px",
                 tags$span(icon("thumbs-up"), " Like"), tags$span(icon("comment"), " Comment"), tags$span(icon("retweet"), " Repost"), tags$span(icon("paper-plane"), " Send")))
    })

    # ---- publish
    observeEvent(input$publish, {
      c0 <- cred() %||% list()
      if (!li_ready(c0)) return(say("status-error", LI_CRED_FILE, " needs access_token and organization_id (see \"How to set up\")."))
      if (!nzchar(trimws(input$text %||% ""))) return(say("status-error", "The post has no text."))
      if (nchar(input$text) > 3000) return(say("status-error", "LinkedIn allows 3,000 characters in a post."))
      p <- problem(); if (!is.null(p)) return(say("status-error", p))
      chk <- hub_post_checks(input$text, "linkedin_post", nrow(kind(files())$img), alt_values(), link_check = TRUE)
      session$userData$li_checks <- chk
      if (!hub_post_ok(chk)) return(output$result <- renderUI(hub_post_checks_ui(chk)))
      showModal(modalDialog(title = "Publish on LinkedIn?", sprintf("The post goes to the company page %s at once, visible to everyone.", c0$page_name %|li|% li_author(c0)),
                            footer = tagList(modalButton("Cancel"), actionButton(ns("publish_ok"), "Publish", class = "btn-primary"))))
    })
    # 1.4.30: the text that is published - links to the website carry campaign tags when ticked
    post_text <- function() { t <- trimws(input$text %||% ""); if (isTRUE(input$ob_tag)) hub_utm_tag(t, "linkedin", input$ob_campaign %||% "") else t }
    observeEvent(input$publish_ok, {
      removeModal()
      c0 <- cred() %||% list(); k <- kind(files())
      with_renew <- function(f) tryCatch(f(c0), error = function(e) {
        if (!grepl("HTTP 401", conditionMessage(e)) || !nzchar(c0$refresh_token %|li|% "")) stop(e)
        n <- li_refresh(c0); li_cred_write(n); c0 <<- utils::modifyList(c0, n); cred(c0); f(c0)
      })
      nid <- showNotification("Uploading the material and publishing...", duration = NULL)
      r <- tryCatch({
        doc <- if (nrow(k$doc)) with_renew(function(cc) li_upload(cc, "documents", readBin(k$doc$path[1], "raw", file.size(k$doc$path[1])))) else NULL
        imgs <- vapply(seq_len(nrow(k$img)), function(i) with_renew(function(cc) li_upload(cc, "images", readBin(k$img$path[i], "raw", file.size(k$img$path[i])))), "")
        with_renew(function(cc) li_post(cc, post_text(), images = imgs, alt = alt_values(), document = doc,
                                        document_title = if (nzchar(input$doc_title %||% "")) input$doc_title else if (nrow(k$doc)) k$doc$name[1] else ""))
      }, error = function(e) e)
      removeNotification(nid)
      if (inherits(r, "error")) return(say("status-error", conditionMessage(r)))
      hub_post_log("linkedin_post", post_text(), if (nzchar(r)) paste0("https://www.linkedin.com/feed/update/", r, "/") else "", alt_values(), session$userData$li_checks %||% list())
      # 1.4.30: shared log (BigQuery communications + campaign) and optional follow-up
      fu <- input$ob_follow; fu <- if (length(fu) && !is.na(fu[1]) && nzchar(as.character(fu[1]))) as.Date(fu[1]) else NA
      camp <- hub_campaign_clean(input$ob_campaign %||% ""); if (!nzchar(camp)) camp <- hub_campaign_default("linkedin")
      cid <- tryCatch(hub_follow_up(api_manager, fu, "LinkedIn", substr(post_text(), 1, 60), "linkedin"), error = function(e) "")
      tryCatch(hub_comms_log(api_manager, "linkedin", post_text(), substr(post_text(), 1, 80), character(0), "", camp, fu, cid,
                             url = if (nzchar(r)) paste0("https://www.linkedin.com/feed/update/", r, "/") else ""), error = function(e) NULL)
      say("status-success", "Published on LinkedIn", if (nzchar(r)) tagList(" (", tags$a(href = paste0("https://www.linkedin.com/feed/update/", r, "/"), target = "_blank", "open the post"), ").") else ".")
    })
  })
}
