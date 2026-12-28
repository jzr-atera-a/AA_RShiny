# tests/hub/test_1461.R - advanced architectures (1.4.61). Run from the app folder: Rscript tests/hub/test_1461.R
Sys.setenv(HUB_ROOT = Sys.getenv("HUB_ROOT", getwd())); suppressWarnings(suppressPackageStartupMessages(source("tests/hub/load_bns.R"))); attach(BNS_ENV)
ok <- 0; chk <- function(x, what) { if (!isTRUE(x)) stop("FAILED: ", what); ok <<- ok + 1 }
fx <- list.files("tests/hub/fixtures_adv", "txt$", full.names = TRUE); chk(length(fx) == 14, "14 fixtures")
ds <- c(lapply(names(TD_ARCH_TYPES), td_arch_reference), lapply(fx, function(f) parse_techdesign_text(paste(readLines(f, encoding = "UTF-8"), collapse = "\n"))))
for (d in ds) { t <- paste(d$arch$type, if (nzchar(d$arch$drawing)) "reference" else "generated"); l <- td_layout_arch(d, "x"); n <- lengths(regmatches(l$svg, gregexpr('class="td-node"', l$svg)))
  chk(n == nrow(d$components), paste(t, "every box is drawn")); chk(inherits(xml2::read_xml(td_arch_vector_svg(d)), "xml_document"), paste(t, "valid SVG"))
  r <- techdesign_to_row(d, "id", "n"); chk(r$diagram_kind == d$arch$type, paste(t, "kind")); d2 <- techdesign_from_row(r); chk(identical(td_layout_arch(d2, "x")$svg, l$svg), paste(t, "same drawing from the table row"))
  chk(identical(td_layout_arch(parse_techdesign_text(techdesign_to_text(d2)), "x")$svg, l$svg), paste(t, "same drawing from the text box")) 
  R <- l$R; if (length(R)) { M <- do.call(rbind, R); bad <- FALSE; for (i in seq_len(nrow(M) - 1)) { j <- (i + 1):nrow(M); if (any(M[i, 1] < M[j, 1] + M[j, 3] - 1 & M[j, 1] < M[i, 1] + M[i, 3] - 1 & M[i, 2] < M[j, 2] + M[j, 4] - 1 & M[j, 2] < M[i, 2] + M[i, 4] - 1)) bad <- TRUE }; chk(!bad, paste(t, "no boxes on top of each other")) } }
o <- parse_techdesign_text(paste(readLines("tests/hub/fixtures_td_rag.txt"), collapse = "\n")); chk(is.null(o$arch) && !grepl("arch", td_extras_json(o)), "an original design stays an original design")
cat("test_1461: all", ok, "checks passed\n")
