# R/checks.R - checks the app makes by itself, instantly and without AI: rough criteria coverage, an analysis meter, evidence
# and citation checks, the answer-sheet instructions, readability, and the elements each question requires. They are signals
# to look at, not verdicts: the criteria feedback stays the real judge.

STOP <- c("a","an","the","and","or","of","to","in","on","for","with","as","by","at","from","its","it","is","are","be","this","that","these","those","each","every","which","who","what","how","why","than","then","not","only","rather","such","into","their","them","they","there","where","when","whole","answer","student","example","examples","explains","explain","analyses","analyse","uses","use","used","identifies","identify","shows","show","sets","set","covers","clearly","including","between","against","about","more","most","also","own","any","all","one","two","three","five","several","specific","given","main","does","do","can","could","would","should","may","might","other","its","so","if","e.g","eg","for","example","examines","examine","through","type","types","distinct","takes","rather","listing","whole","well","ways","each","both","answer","question")
stem5 <- function(w) substr(gsub("(ies|es|s|ed|ing|ly|al)$", "", tolower(w)), 1, 6)
crit_words <- function(text) { w <- tolower(unlist(strsplit(gsub("[^A-Za-z -]", " ", text), "[ -]+"))); w <- w[nchar(w) >= 4 & !w %in% STOP]; w[!duplicated(stem5(w))] }
crit_keywords <- function(text) stem5(crit_words(text))
draft_stems <- function(draft) unique(stem5(unlist(strsplit(gsub("[^A-Za-z -]", " ", draft), "[ -]+"))))
# share of a criterion's key words that appear in the draft (rough)
coverage <- function(q, draft) { ds <- draft_stems(draft)
  do.call(rbind, lapply(c(q$criteria), function(c) { w <- crit_words(c$text); k <- stem5(w); hit <- k %in% ds
    data.frame(id = c$id, keywords = length(k), found = sum(hit), share = if (length(k)) mean(hit) else 0, missing = paste(head(w[!hit], 6), collapse = ", "), stringsAsFactors = FALSE) })) }

paragraphs <- function(x) { p <- trimws(unlist(strsplit(x %||% "", "\n\\s*\n"))); p[nzchar(p)] }
sentences <- function(x) { s <- trimws(unlist(strsplit(gsub("\n", " ", x %||% ""), "(?<=[.!?])\\s+(?=[A-Z0-9(\"])", perl = TRUE))); s[nzchar(s)] }

ANALYTIC <- c("because", "therefore", "thus", "hence", "however", "although", "whereas", "while", "consequently", "as a result", "this suggests", "this means", "this shows", "this implies", "implies", "suggests", "indicates", "compared with", "in contrast", "on the other hand", "despite", "nevertheless", "which led", "led to", "caused", "due to", "so that", "if ", "unless", "depends", "evidence", "arguably", "overall", "in conclusion", "the reason", "the effect", "the impact", "weakness", "strength", "limitation", "trade-off", "outweigh", "more important", "less important", "likely", "unlikely")
DESCRIPT <- c(" is ", " are ", " was ", " were ", "there is", "there are", "consists of", "is called", "is known as", "is defined as", "includes", "such as", "for instance", "firstly", "secondly", "also")
count_terms <- function(x, terms) { x <- paste0(" ", tolower(x), " "); sum(vapply(terms, function(t) lengths(regmatches(x, gregexpr(t, x, fixed = TRUE))), 0)) }
analysis_meter <- function(draft) { p <- paragraphs(draft); if (!length(p)) return(data.frame())
  do.call(rbind, lapply(seq_along(p), function(i) { a <- count_terms(p[i], ANALYTIC); d <- count_terms(p[i], DESCRIPT); w <- words_of(p[i])
    data.frame(paragraph = i, words = w, analytic = a, descriptive = d, score = round(100 * a / max(1, a + d)), label = if (a >= max(2, d)) "analytical" else if (a >= 1) "mixed" else "descriptive", stringsAsFactors = FALSE) })) }

CITE_RE <- "\\([A-Z][^()]{1,80}?,? (19|20)[0-9]{2}[a-z]?[^()]{0,40}\\)"
evidence_checks <- function(draft, refs = "") { p <- paragraphs(draft)
  rows <- lapply(seq_along(p), function(i) { x <- p[i]; yrs <- lengths(regmatches(x, gregexpr("\\b(19|20)[0-9]{2}\\b", x))); figs <- lengths(regmatches(x, gregexpr("[0-9]+(\\.[0-9]+)?\\s?(%|bp|points|pips|bn|billion|million|trillion)", x, ignore.case = TRUE)))
    ci <- lengths(regmatches(x, gregexpr(CITE_RE, x))); data.frame(paragraph = i, dates = yrs, figures = figs, citations = ci, flag = if ((figs + yrs) > 0 && ci == 0) "figures or dates with no citation" else if (words_of(x) > 120 && ci == 0) "a long paragraph with no citation" else "", stringsAsFactors = FALSE) })
  tab <- if (length(rows)) do.call(rbind, rows) else data.frame()
  cites <- unique(regmatches(draft, gregexpr(CITE_RE, draft))[[1]]); authors <- trimws(gsub("^\\(|,? (19|20)[0-9]{2}.*$", "", cites)); authors <- gsub(" et al\\.?| and .*| & .*", "", authors)
  refl <- tolower(refs); missing <- cites[!vapply(authors, function(a) grepl(tolower(a), refl, fixed = TRUE), TRUE)]
  list(table = tab, citations = cites, not_in_refs = missing) }

instruction_checks <- function(draft) { qs <- regmatches(draft, gregexpr("[\"\u201c][^\"\u201d]+[\"\u201d]", draft))[[1]]; longq <- qs[vapply(qs, words_of, 0) > 30]
  qw <- sum(vapply(qs, words_of, 0)); figs <- unique(regmatches(draft, gregexpr("(Figure|Chart|Table|Diagram) [0-9]+", draft))[[1]])
  unlab <- figs[!vapply(figs, function(f) { i <- regexpr(f, draft, fixed = TRUE); win <- substr(draft, i, i + 400); grepl("source:|own work|adapted from|retrieved from|\\(.*(19|20)[0-9]{2}\\)", win, ignore.case = TRUE) }, TRUE)]
  list(long_quotes = longq, quoted_words = qw, quoted_share = if (words_of(draft)) qw / words_of(draft) else 0, figures = figs, unlabelled = unlab) }

readability <- function(draft) { s <- sentences(draft); if (!length(s)) return(NULL); sl <- vapply(s, words_of, 0); p <- paragraphs(draft); pl <- vapply(p, words_of, 0)
  w <- tolower(unlist(strsplit(gsub("[^A-Za-z' ]", " ", draft), "\\s+"))); w <- w[nchar(w) >= 5 & !w %in% STOP]; tb <- sort(table(w), decreasing = TRUE); rep <- tb[tb >= max(4, length(w) / 60)]
  pas <- lengths(regmatches(s, gregexpr("\\b(is|are|was|were|be|been|being)\\s+[a-z]+ed\\b", tolower(s))))
  list(sentences = length(s), avg = round(mean(sl), 1), long = s[sl > 35], paragraphs = length(p), long_par = which(pl > 200), repeated = head(rep, 8), passive_share = round(100 * mean(pas > 0))) }

# elements each question requires, counted from fixed word lists (distinct terms found / needed)
REQ <- list(
  u1_1a = list(list("Primary and secondary market", c("primary market|ipo|listing|flotation", "secondary market|trading of"), 2), list("How trading works", c("order book|order-driven|quote-driven|auction|market maker|sets|electronic"), 1), list("Clearing and settlement, regulation", c("clearing|settlement|regulat|fca|sec |listing rules"), 1)),
  u1_1b = list(list("A political event, dated", c("election|referendum|brexit|government|war|sanction|tariff|budget|minister|president|parliament"), 1), list("A macro announcement", c("gdp|cpi|inflation|unemployment|payroll|interest rate|pmi|retail sales|central bank|rate decision"), 1), list("Dates (years) given", c("(19|20)[0-9]{2}"), 2), list("A chart referred to", c("figure [0-9]|chart [0-9]|figure|chart"), 1)),
  u1_2 = list(list("Three asset classes", c("currenc|forex|fx\\b|exchange rate", "bond|gilt|treasur|yield", "equit|stock|share|index", "commodit|oil|gold|crude|metal"), 3), list("Specific releases", c("payroll|nfp|cpi|inflation|gdp|pmi|unemployment|retail sales|rate decision"), 2), list("Surprise against expectations", c("consensus|forecast|expect|surprise|estimate"), 1)),
  u1_3 = list(list("FIVE participant types", c("central bank", "commercial bank|investment bank|interbank|dealer bank", "hedge fund", "corporat|multinational|importer|exporter", "retail trader|individual|retail", "pension fund|asset manager|fund manager|institutional investor", "sovereign wealth", "government", "broker|market maker|liquidity provider|ecn"), 5), list("History milestones", c("gold standard", "bretton woods", "1971|nixon|float", "euro|electronic|internet|ecn"), 2), list("Structure", c("over-the-counter|otc|decentrali", "spot", "forward|swap", "london|new york|tokyo|session"), 3)),
  u1_4a = list(list("Both products", c("spread bet", "cfd|contract for difference"), 2), list("Leverage and margin", c("leverage|margin"), 1), list("Costs and risk", c("financing|overnight|funding|spread|counterparty|lose money|negative balance"), 2)),
  u1_4b = list(list("Ownership and dividends", c("own|ownership|dividend|voting"), 2), list("Costs", c("commission|stamp duty|fees|charges"), 1), list("Comparison with 4(a)", c("spread bet|cfd|leverage"), 1)),
  u2_1 = list(list("Several biases", c("loss aversion", "disposition", "overconfiden", "confirmation", "herd", "anchoring", "recency", "availability", "hindsight", "gambler"), 3), list("Theory", c("prospect theory|kahneman|tversky|behavioural finance|heuristic"), 1), list("Causes and effects", c("cause|because|leads to|result", "effect|impact|consequence"), 2)),
  u2_2 = list(list("Phases of the cycle", c("accumulation", "mark-up|markup|advance", "distribution", "mark-down|markdown|decline"), 3), list("Retail and professional", c("retail", "professional|institution|smart money"), 2), list("Economic cycle", c("economic cycle|business cycle|recession|expansion|gdp"), 1)),
  u2_3i = list(list("Named chart patterns", c("head and shoulders", "double top|double bottom", "triangle", "flag|pennant", "rectangle", "wedge", "cup and handle"), 3), list("Price targets", c("target|measured move|objective|projection"), 1), list("Avoids candlesticks", c("!doji|hammer|engulfing|shooting star|harami|morning star|candlestick"), 0)),
  u2_3ii = list(list("Exactly three tools named", c("volume", "rsi|relative strength", "moving average", "macd", "fibonacci", "bollinger", "stochastic", "adx", "obv|on-balance"), 3)),
  u2_4i = list(list("Pivot levels", c("pivot point|\\bpp\\b", "s1|support 1|first support", "r1|resistance 1|first resistance"), 2), list("High, low and close", c("high", "low", "close"), 3)),
  u2_4ii = list(list("All three straddles", c("morning straddle|morning", "news straddle|news", "option"), 3), list("Options straddle mechanics", c("call", "put", "strike|expiry|premium"), 3)),
  u2_4iii = list(list("Holy Grail rules", c("adx", "ema|moving average", "pullback|retrace", "stop"), 3), list("Origin", c("raschke|connors"), 1)),
  u3_1 = list(list("All six plan elements", c("justif|chose|chosen|selected", "objective|goal|target return|drawdown", "decision process|process|checklist", "trigger", "profit target|target", "manage|trailing|position size|risk per trade"), 6), list("Measurable objective", c("[0-9]+(\\.[0-9]+)?\\s?%"), 1)),
  u3_2 = list(list("Measures reported", c("win rate|hit rate", "risk.reward|r:r|rrr", "drawdown", "profit|loss|p/l|return", "adher"), 4), list("Deviations", c("deviat|did not follow|broke|override|exception"), 1), list("Specific trades", c("[0-9]{1,2}(st|nd|rd|th)? (oct|nov|october|november)|trade [0-9]+|[0-9]{1,2}/1[01]"), 2)),
  u3_3 = list(list("Strengths and weaknesses", c("strength", "weakness"), 2), list("Market conditions", c("trend|ranging|range|volatil|regime"), 1), list("Improvements", c("improve|refine|change|would add|next time|adjust"), 1)))
required_checks <- function(qid, draft) { r <- REQ[[qid]]; if (is.null(r)) return(data.frame()); x <- tolower(draft)
  do.call(rbind, lapply(r, function(e) { neg <- grepl("^!", e[[2]][1]); pats <- sub("^!", "", e[[2]]); found <- vapply(pats, function(p) grepl(p, x, perl = TRUE), TRUE)
    if (neg) return(data.frame(element = e[[1]], found = sum(found), needed = 0, ok = !any(found), detail = if (any(found)) "candlestick terms found: this question excludes them" else "none found", stringsAsFactors = FALSE))
    n <- if (length(pats) == 1) lengths(regmatches(x, gregexpr(pats, x, perl = TRUE))) else sum(found)
    data.frame(element = e[[1]], found = n, needed = e[[3]], ok = n >= e[[3]], detail = "", stringsAsFactors = FALSE) })) }

# one summary of every automatic check (used by the Checks tab, the dashboard profile and the submission check)
all_checks <- function(q, draft, refs = "") { wc <- words_of(draft)
  list(words = wc, target = q$words, coverage = coverage(q, draft), meter = analysis_meter(draft), evidence = evidence_checks(draft, refs), instr = instruction_checks(draft), read = readability(draft), req = required_checks(q$id, draft)) }
check_flags <- function(ch) { f <- character(0); m <- ch$meter; e <- ch$evidence$table
  if (nrow(m) && mean(m$label == "descriptive") > 0.5) f <- c(f, "mostly descriptive paragraphs")
  if (nrow(e) && any(nzchar(e$flag))) f <- c(f, "figures or dates without a citation")
  if (length(ch$evidence$not_in_refs)) f <- c(f, "citations missing from the reference list")
  if (length(ch$instr$long_quotes)) f <- c(f, "a quotation over 30 words"); if (length(ch$instr$unlabelled)) f <- c(f, "a figure without a source line")
  if (!is.null(ch$read) && length(ch$read$long)) f <- c(f, "sentences over 35 words"); if (nrow(ch$req) && any(!ch$req$ok)) f <- c(f, "a required element missing")
  if (ch$words > 0 && ch$words < 0.8 * ch$target) f <- c(f, "well under the word guidance"); if (ch$words > 1.1 * ch$target) f <- c(f, "over the word guidance"); f }

# the question decoder: what each command word asks at Level 5 (fixed text)
COMMAND_WORDS <- list(
  "critically examine" = "Look at the topic closely and question it: test the claims against evidence, consider other explanations and the limits of the evidence, and reach a reasoned judgement.",
  "critically" = "Do not accept claims at face value: weigh strengths and weaknesses of the evidence and arguments, and give your judgement.",
  "analyse" = "Break the topic into its parts and show how they relate: explain causes, mechanisms and effects, not only what happens.",
  "evaluate" = "Judge the value or success of something: set out strengths and weaknesses with evidence and reach a clear conclusion.",
  "assess" = "Weigh up how important or effective something is, using evidence, and say how far it holds.",
  "examine" = "Look at the topic in detail, including how it works and why, with evidence.",
  "discuss" = "Present the main points and different views, with evidence, and draw a reasoned conclusion.",
  "explain" = "Make clear how and why something happens or works, with reasons and examples.",
  "identify" = "Name or point out the items asked for, clearly and precisely.",
  "select" = "Choose one and make it clear which, then keep the answer focused on it.",
  "develop" = "Build something complete and usable (here, a plan) with each part justified.",
  "use examples" = "Support each main point with a specific, real and dated example.",
  "using examples" = "Support each main point with a specific, real and dated example.",
  "justification" = "Give the reasons for each choice, showing why it is better than the alternatives.")
COMMAND_PAT <- c("critically examine" = "critically examin(e|ing)", "critically" = "critical(ly)?", "analyse" = "analy[sz](e|es|ing|is)", "evaluate" = "evaluat(e|es|ing|ion)", "assess" = "assess(es|ing)?",
  "examine" = "examin(e|es|ing)", "discuss" = "discuss(es|ing)?", "explain" = "explain(s|ing)?", "identify" = "identif(y|ies|ying)", "select" = "select(s|ing)?", "develop" = "develop(s|ing)?", "use examples" = "use examples", "using examples" = "using examples", "justification" = "justif(y|ication)")
decode_question <- function(text) { found <- names(COMMAND_PAT)[vapply(COMMAND_PAT, function(p) grepl(paste0("\\b", p, "\\b"), text, ignore.case = TRUE, perl = TRUE), TRUE)]
  if ("critically examine" %in% found) found <- setdiff(found, c("critically", "examine")); if ("using examples" %in% found) found <- setdiff(found, "use examples"); found }
highlight_question <- function(text) { h <- htmltools::htmlEscape(text); for (k in decode_question(text)) h <- gsub(paste0("(?i)\\b(", COMMAND_PAT[[k]], ")\\b(?![^<]*</mark>)"), "<mark>\\1</mark>", h, perl = TRUE); h }
