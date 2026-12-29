dir.create("tests/hub/gallery", recursive = TRUE, showWarnings = FALSE)   # 1.4.21: the folder is not in the zip
# LaTeX (MathJax) and Mermaid verification page, with local copies of both libraries (npm, /tmp/d3t).
Sys.setenv(HUB_ROOT = getwd()); source("tests/hub/load_bns.R"); source("R/hub_funding.R"); options(hub.latex = TRUE); e <- BNS_ENV
fx <- function(id) paste(readLines(sprintf("tests/hub/fixtures/%s.txt", id)), collapse = "\n")
cap <- e$parse_sixsigma_text(fx("process_capability"), "x"); chart <- as.character(e$render_sixsigma(cap, "process_capability"))
src <- data.frame(id = "S1", author = "Financial Conduct Authority", year = "2024", title = "Contracts for difference", url = "https://www.fca.org.uk/firms/contracts-for-difference",
                  quote = "", supports = "retail CFD losses", ok = TRUE, why = "", stringsAsFactors = FALSE)
fm <- data.frame(id = c("F1", "F2"), label = c("Pivot point", "Expected value"), latex = c("P=\\frac{H+L+C}{3}", "EV=\\sum_i p_i x_i"), meaning = c("Average of yesterday's high, low and close", "Probability-weighted payoff"), stringsAsFactors = FALSE)
caption <- hub_caption_html("Rules Table", "Trading Rules: Pivot Points", list(sources = src, formulas = fm))
bf <- tryCatch({ source("modules/Knowledge Suite/Book Summary/visualizations.R", local = TRUE); hub_book_formula("C_p = \\frac{USL-LSL}{6\\sigma}") }, error = function(err) "")
mm1 <- hub_fund_theme("flowchart TD\n  subgraph WP1[Work package 1: Pilot design]\n    A[Site survey, Bristol] --> B[Safety case]\n  end\n  subgraph WP2[Work package 2: Trial]\n    C[6-month shuttle trial] --> D[Passenger feedback]\n  end\n  B -->|approval| C\n  D --> E[Final report to Innovate UK]", "mermaid")
mm2 <- hub_fund_theme("timeline\n  title AV pilot timeline\n  2027 Q1 : Site survey : Safety case\n  2027 Q2 : Trial starts\n  2027 Q4 : Final report", "mermaid")
css <- paste(readLines("www/bns/bns.css"), collapse = "\n")
writeLines(c('<html><head><meta charset="utf-8"><style>', css, '</style>',
  '<script type="text/x-mathjax-config">MathJax.Hub.Config({tex2jax:{inlineMath:[["$","$"],["\\\\(","\\\\)"]],processEscapes:true},showProcessingMessages:false,messageStyle:"none"});</script>',
  '<script src="/tmp/d3t/node_modules/mathjax/MathJax.js?config=TeX-AMS-MML_HTMLorMML"></script><script src="/tmp/d3t/node_modules/mermaid/dist/mermaid.min.js"></script></head>',
  '<body style="width:1180px;margin:16px;font-family:Segoe UI,Arial"><div class="bns-scope">', chart, '<h3>Caption with formulas and verified sources</h3>', caption,
  '<h3>Book card formula</h3><div class="formula-box">', bf, '</div>',
  '<h3>Funding diagrams (Mermaid, Hub theme)</h3><pre class="mermaid" style="font-family:Arial,Helvetica,sans-serif;background:none;border:0">', htmltools::htmlEscape(mm1), '</pre><pre class="mermaid" style="font-family:Arial,Helvetica,sans-serif;background:none;border:0">', htmltools::htmlEscape(mm2), '</pre>',
  '</div><script>mermaid.initialize({startOnLoad:true});</script></body></html>'), "tests/hub/gallery/verify_latex_mermaid.html")
