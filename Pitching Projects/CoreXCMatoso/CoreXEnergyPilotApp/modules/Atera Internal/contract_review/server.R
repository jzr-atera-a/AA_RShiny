# modules/Atera Internal/contract_review/server.R

contract_review_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$pay <- plotly::renderPlotly({
      lab <- c("Phase 1 advance", "Phase 1 balance", "Phase 2 advance", "Phase 2 held (1%)", "Extra Phase 2 days")
      v <- c(4480, 1120, 6720, 1680, 4200)
      plotly::plot_ly(x = factor(lab, levels = lab), y = v, type = "bar",
                      marker = list(color = c(COL$green, COL$bright, COL$green, COL$red, COL$grey)),
                      text = paste0("\u00a3", fmt_int(v)), textposition = "outside",
                      hovertext = c("On Phase 1 notice (paid within 5 WD)", "Phase 1 criteria met and Site accepted", "On Phase 2 notice",
                                    "Phase 2 criteria and 1% met or treated as met", "Only with Supplier approval in advance"), hoverinfo = "text") %>%
        apply_plotly_theme(y_title = "\u00a3 (VAT included)", legend = FALSE, y_range = c(0, 8000), title = "Maximum \u00a318,200")
    })
    output$risk <- plotly::renderPlotly({
      cat <- c("Held payment (1%)", "Free extension days (6.6c)", "Free correction days (7.2)", "Twin fixes shared (4.6)")
      drafted <- c(1680, 5 * 700, 4 * 700, 700)
      asked <- c(1680, 0, 2 * 700, 0)
      plotly::plot_ly(x = c("As drafted", "As requested"), y = c(drafted[1], asked[1]), type = "bar", name = cat[1], marker = list(color = COL$red)) %>%
        plotly::add_bars(y = c(drafted[2], asked[2]), name = cat[2], marker = list(color = COL$amber)) %>%
        plotly::add_bars(y = c(drafted[3], asked[3]), name = cat[3], marker = list(color = COL$purple)) %>%
        plotly::add_bars(y = c(drafted[4], asked[4]), name = cat[4], marker = list(color = COL$grey)) %>%
        apply_plotly_theme(y_title = "\u00a3 at risk (approx.)", barmode = "stack",
                           title = paste0("\u00a3", fmt_int(sum(drafted)), " drafted vs \u00a3", fmt_int(sum(asked)), " requested"))
    })
    output$issues <- DT::renderDT({
      d <- data.frame(
        `#` = 1:11,
        Clause = c("6", "6.6(c), 7.2, 4.6", "2.2, 8.3", "8.4, 14.2", "5.3, 8.5", "Sch. 5 Part B", "Sch. 1, 7.2", "11.2", "3.4, 4.4", "New, 12.3", "Final"),
        Request = c("1% as a committed milestone, not a guarantee; conditions on on/off periods, 25 counted days, data on time",
                    "Free work only for own errors, max 2 days; paid extension; Twin fixes with Digital2win unless analytics",
                    "Time reservation with longstop 31 Jan 2027; preparation work recognised",
                    "Phase 1 fee fixed once notice given, also if the Client stops",
                    "Deemed acceptance after 3 WD; 8.5 reduced to 10 WD",
                    "Milestones [3%] by 5 Mar and [1.5%] by 16 Apr; miss = recovery plan, not breach",
                    "Not responsible for the modelling lead's work; ranking corrections shared",
                    "Client workspace with R/Python and named account by 18 Jan, else Site Cause",
                    "Meetings inside fee; 'within one WD'; Phase 2 starts at 15 days",
                    "Atera named as delivery partner and analytics lead; 12.3 limited to the Site, both ways",
                    "See the final clean version (and Atera-related proposal sections) before final approval"),
        Status = "Sent 23 Dec \u2013 awaiting reply", check.names = FALSE)
      dt_dark(d, page = 11)
    })
  })
}
