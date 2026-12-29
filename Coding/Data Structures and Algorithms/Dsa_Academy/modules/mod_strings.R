# modules/mod_strings.R — String Algorithms (11.0): KMP, Rabin–Karp, Z-algorithm, Manacher

str_chars <- function(x, max_n = 40) {
  x <- gsub("[[:space:]]+", "", x %||% "")
  head(strsplit(x, "")[[1]], max_n)
}
# a row of n cells where only positions [s, s + length(p) - 1] carry the pattern; the rest are blank
str_aligned <- function(p, s, n, cls) {
  vals <- rep("\u00B7", n); cl <- rep("dim", n)
  for (k in seq_along(p)) { pos <- s + k - 1; if (pos >= 1 && pos <= n) { vals[pos] <- p[k]; cl[pos] <- cls[k] } }
  list(vals = vals, cls = cl)
}

strings_ui <- function(id) {
  ns <- NS(id)
  tagList(
    topic_hero("\U0001F524", "String Algorithms",
      "Searching text without re-reading it. A naive search can compare O(n\u00B7m) characters; KMP, the Z-algorithm and Rabin\u2013Karp do it in O(n + m) by reusing what a failed match already told them. Manacher finds every palindrome in linear time.",
      c("KMP failure function", "KMP search", "Rabin\u2013Karp rolling hash", "Z-algorithm", "Manacher", "Naive vs linear race")),

    topic_tabs(ns,
      visual = tagList(
        fluidRow(
          box(title = "KMP step 1 \u2014 the failure function (longest proper prefix that is also a suffix)", status = "primary", solidHeader = TRUE, width = 6,
            textInput(ns("lps_p"), "Pattern:", "ABABCABAB"),
            stepper_ui(ns, "lps"),
            uiOutput(ns("lps_viz"), class = "str-rows")
          ),
          box(title = "KMP step 2 \u2014 search without moving backwards in the text", status = "primary", solidHeader = TRUE, width = 6,
            fluidRow(column(7, textInput(ns("kmp_t"), "Text:", "ABABDABABCABABCABAB")),
                     column(5, textInput(ns("kmp_p"), "Pattern:", "ABABCABAB"))),
            stepper_ui(ns, "kmp"),
            uiOutput(ns("kmp_viz"), class = "str-rows")
          )
        ),
        fluidRow(
          box(title = "Rabin\u2013Karp \u2014 a rolling hash slides in O(1)", status = "primary", solidHeader = TRUE, width = 6,
            fluidRow(column(5, textInput(ns("rk_t"), "Text:", "ABRACADABRACAD")),
                     column(3, textInput(ns("rk_p"), "Pattern:", "DAB")),
                     column(4, selectInput(ns("rk_mod"), "Modulus:", c("13 (many collisions)" = 13, "101" = 101, "1,000,000,007" = 1000000007), selected = 13))),
            stepper_ui(ns, "rk"),
            uiOutput(ns("rk_viz"), class = "str-rows")
          ),
          box(title = "Z-algorithm \u2014 reuse the Z-box [l, r]", status = "primary", solidHeader = TRUE, width = 6,
            textInput(ns("z_s"), "String (try pattern + '$' + text):", "aab$baabaa"),
            stepper_ui(ns, "z"),
            uiOutput(ns("z_viz"), class = "str-rows")
          )
        ),
        fluidRow(
          box(title = "Manacher \u2014 every palindrome centre in O(n)", status = "primary", solidHeader = TRUE, width = 7,
            textInput(ns("mn_s"), "String:", "abacabadx"),
            stepper_ui(ns, "mn"),
            uiOutput(ns("mn_viz"), class = "str-rows")
          ),
          box(title = "Race: character comparisons, naive vs KMP", status = "primary", solidHeader = TRUE, width = 5,
            sliderInput(ns("race_n"), "Text length n (text = a\u2026a, pattern = a\u2026ab):", min = 20, max = 400, value = 200, step = 20),
            sliderInput(ns("race_m"), "Pattern length m:", min = 2, max = 40, value = 12, step = 1),
            plotlyOutput(ns("race_plot"), height = "250px"),
            uiOutput(ns("race_note"))
          )
        )
      ),

      learn = tagList(
        insight_cards(
          when = c("Find a pattern in a text, or every occurrence of it \u2192 KMP or the Z-algorithm (O(n + m)).",
                   "Many patterns of the same length, or comparing substrings fast \u2192 Rabin\u2013Karp / polynomial hashing.",
                   "'Shortest string to add to make a palindrome', 'repeated substring pattern' \u2192 the failure function of s + '#' + reverse(s), or of s itself.",
                   "Longest palindromic substring in O(n) \u2192 Manacher; in an interview, expand-around-centre O(n\u00B2) is usually enough.",
                   "Many patterns at once \u2192 a trie with failure links (Aho\u2013Corasick)."),
          pitfalls = c("The failure function is for <b>proper</b> prefixes: lps[i] < i + 1, otherwise every string matches itself.",
                       "After a full match set j = lps[m \u2212 1] to find overlapping matches, not j = 0.",
                       "Rabin\u2013Karp: equal hashes are only a <i>candidate</i>. Always confirm character by character (or accept a tiny error rate with a large random modulus).",
                       "Negative values after subtracting the outgoing character \u2014 add the modulus before taking % again.",
                       "Python slicing <code>s[i:j] == p</code> copies: it hides an O(m) cost inside a loop."),
          tips = c("Say the naive bound first (O(n\u00B7m)) and the input that triggers it (aaaa\u2026ab).",
                   "Explain KMP in one sentence: 'when a match fails, the failure table tells me how much of the pattern is still matched, so the text pointer never goes back'.",
                   "For hashing, name the modulus and base and say how you handle collisions.",
                   "<code>in</code> / <code>find</code> in Python are fine in practice; interviewers ask for KMP to see whether you know why it is linear.")
        ),
        fluidRow(
          box(title = "Which string algorithm?", status = "info", solidHeader = TRUE, width = 7,
            cplx_table(data.frame(
              Algorithm = c("Naive scan", "KMP (Knuth, Morris and Pratt, 1977)", "Z-algorithm", "Rabin\u2013Karp (Karp and Rabin, 1987)", "Manacher (1975)", "Trie / Aho\u2013Corasick"),
              Preprocess = c("none", "O(m) failure table", "O(n + m) on p$t", "O(m) pattern hash", "O(n)", "O(total pattern length)"),
              Search = c("O(n \u00B7 m) worst", "O(n)", "O(n + m)", "O(n + m) expected", "\u2014", "O(n + matches)"),
              Best.for = c("tiny inputs", "one pattern, streaming text", "one pattern, simple code", "many patterns / substring equality", "all palindromes", "dictionary of patterns"),
              stringsAsFactors = FALSE))
          ),
          box(title = "Why KMP is linear", status = "info", solidHeader = TRUE, width = 5,
            callout("The text pointer <b>i</b> only moves forward: n steps. The matched length <b>j</b> rises by at most 1 per step and each fallback lowers it, so the total number of fallbacks is at most n too. Together: at most 2n comparisons.", "info"),
            callout("<b>Rolling hash:</b> h(s[i+1..i+m]) = (h(s[i..i+m\u22121]) \u2212 s[i]\u00B7B<sup>m\u22121</sup>)\u00B7B + s[i+m]  (mod M). One subtraction, one multiplication, one addition per slide.", "tip")
          )
        ),
        fluidRow(
          box(title = "Templates worth memorising (Python)", status = "primary", solidHeader = TRUE, width = 12,
            fluidRow(
              column(4,
                dsa_code(
'def build_lps(p):
    lps, k = [0] * len(p), 0
    for i in range(1, len(p)):
        while k and p[i] != p[k]:
            k = lps[k - 1]          # fall back
        if p[i] == p[k]:
            k += 1
        lps[i] = k
    return lps', "KMP failure function"),
                dsa_code(
'def kmp_search(t, p):
    lps, j, out = build_lps(p), 0, []
    for i, c in enumerate(t):
        while j and c != p[j]:
            j = lps[j - 1]
        if c == p[j]:
            j += 1
        if j == len(p):
            out.append(i - j + 1)
            j = lps[j - 1]          # allow overlaps
    return out', "KMP search \u2014 all matches")
              ),
              column(4,
                dsa_code(
'def z_array(s):
    n = len(s); z = [0] * n
    l = r = 0
    for i in range(1, n):
        if i < r:
            z[i] = min(r - i, z[i - l])
        while i + z[i] < n and s[z[i]] == s[i + z[i]]:
            z[i] += 1
        if i + z[i] > r:
            l, r = i, i + z[i]
    return z', "Z-array"),
                dsa_code(
'def rabin_karp(t, p, B=256, M=10**9 + 7):
    m = len(p)
    if m > len(t): return []
    hp = ht = 0; top = pow(B, m - 1, M)
    for i in range(m):
        hp = (hp * B + ord(p[i])) % M
        ht = (ht * B + ord(t[i])) % M
    out = []
    for i in range(len(t) - m + 1):
        if hp == ht and t[i:i + m] == p:
            out.append(i)
        if i + m < len(t):
            ht = ((ht - ord(t[i]) * top) * B + ord(t[i + m])) % M
    return out', "Rabin\u2013Karp")
              ),
              column(4,
                dsa_code(
'def manacher(s):
    t = "#" + "#".join(s) + "#"
    n = len(t); p = [0] * n
    c = r = 0
    for i in range(n):
        if i < r:
            p[i] = min(r - i, p[2 * c - i])
        while (i - p[i] - 1 >= 0 and i + p[i] + 1 < n
               and t[i - p[i] - 1] == t[i + p[i] + 1]):
            p[i] += 1
        if i + p[i] > r:
            c, r = i, i + p[i]
    k = max(range(n), key=p.__getitem__)
    return s[(k - p[k]) // 2:(k + p[k]) // 2]', "Manacher \u2014 longest palindrome")
              )
            )
          )
        )
      ),

      practice = practice_tab(ns, "strings",
        "Knuth, D.E., Morris, J.H. and Pratt, V.R. (1977) 'Fast pattern matching in strings', SIAM Journal on Computing, 6(2).",
        "Karp, R.M. and Rabin, M.O. (1987) 'Efficient randomized pattern-matching algorithms', IBM Journal of Research and Development, 31(2).",
        "Gusfield, D. (1997) Algorithms on Strings, Trees and Sequences. Cambridge University Press.")
    )
  )
}

strings_server <- function(id, progress = NULL) {
  moduleServer(id, function(input, output, session) {

    # ── KMP failure function ───────────────────────────────────────────────
    lps_steps <- reactive({
      p <- str_chars(input$lps_p, 16); m <- length(p)
      validate(need(m >= 2, "Enter a pattern of at least 2 characters."))
      lps <- rep(NA_integer_, m); lps[1] <- 0L; k <- 0L; i <- 2L
      st <- list(list(i = 1, k = 0, lps = lps, line = 1, msg = "lps[0] = 0: a single character has no proper prefix that is also a suffix. k is the length of the prefix matched so far."))
      while (i <= m) {
        if (p[i] == p[k + 1]) {
          k <- k + 1L; lps[i] <- k
          st[[length(st) + 1]] <- list(i = i, k = k, lps = lps, line = 5:6,
            msg = sprintf("p[%d] = '%s' equals p[%d] = '%s' \u2192 the matched prefix grows to %d, so <b>lps[%d] = %d</b>.", i - 1, p[i], k - 1, p[k], k, i - 1, k))
          i <- i + 1L
        } else if (k > 0) {
          old <- k; k <- lps[k]
          st[[length(st) + 1]] <- list(i = i, k = k, lps = lps, line = 3:4,
            msg = sprintf("p[%d] = '%s' \u2260 p[%d] = '%s' \u2192 fall back: k = lps[%d] = %d. The shorter border may still extend.", i - 1, p[i], old, p[old + 1], old - 1, k))
        } else {
          lps[i] <- 0L
          st[[length(st) + 1]] <- list(i = i, k = 0, lps = lps, line = 7,
            msg = sprintf("p[%d] = '%s' does not match p[0] and k is already 0 \u2192 <b>lps[%d] = 0</b>.", i - 1, p[i], i - 1))
          i <- i + 1L
        }
      }
      st[[length(st)]]$msg <- paste(st[[length(st)]]$msg, "<b>Table complete.</b> Every step either moved i forward or shrank k, so the build is O(m).")
      st
    })
    lps <- stepper_server(input, output, session, "lps", lps_steps)
    output$lps_viz <- renderUI({
      p <- str_chars(input$lps_p, 16); s <- lps$cur(); m <- length(p)
      cl <- rep("", m)
      if (s$k > 0) cl[seq_len(s$k)] <- "window"
      if (s$i <= m) cl[s$i] <- "active"
      tagList(
        tags$div(class = "code-title", "pattern"), vrow(p, cl, ptr = list(i = s$i, k = if (s$k > 0) s$k else NA)),
        tags$div(class = "code-title", "lps"), vrow(ifelse(is.na(s$lps), "", s$lps), ifelse(is.na(s$lps), "dim", "sorted")),
        pseudo(c("lps[0] = 0; k = 0", "for i in 1 .. m\u22121:", "  while k > 0 and p[i] \u2260 p[k]:", "      k = lps[k \u2212 1]", "  if p[i] == p[k]: k += 1", "  lps[i] = k", "  (else lps[i] = 0)"), s$line),
        explain(s$msg))
    })

    # ── KMP search ─────────────────────────────────────────────────────────
    kmp_data <- reactive({
      t <- str_chars(input$kmp_t, 30); p <- str_chars(input$kmp_p, 12)
      validate(need(length(p) >= 1 && length(t) >= length(p), "Enter a text at least as long as the pattern."))
      m <- length(p); lps <- integer(m); k <- 0L
      if (m > 1) for (i in 2:m) { while (k > 0 && p[i] != p[k + 1]) k <- lps[k]; if (p[i] == p[k + 1]) k <- k + 1L; lps[i] <- k }
      list(t = t, p = p, lps = lps)
    })
    kmp_steps <- reactive({
      d <- kmp_data(); t <- d$t; p <- d$p; lps <- d$lps; n <- length(t); m <- length(p)
      j <- 0L; found <- integer(0); cmp <- 0L
      st <- list(list(i = 1, j = 0, found = found, cmp = 0, res = "", msg = sprintf("lps = [%s]. i walks the text once; j is how many pattern characters are matched.", paste(lps, collapse = ", "))))
      for (i in seq_len(n)) {
        while (j > 0 && t[i] != p[j + 1]) {
          cmp <- cmp + 1L; old <- j; j <- lps[j]
          st[[length(st) + 1]] <- list(i = i, j = old, found = found, cmp = cmp, res = "bad",
            msg = sprintf("t[%d] = '%s' \u2260 p[%d] = '%s'. Keep i; slide the pattern so <b>j = lps[%d] = %d</b> characters are still matched.", i - 1, t[i], old, p[old + 1], old - 1, j))
        }
        cmp <- cmp + 1L
        if (t[i] == p[j + 1]) {
          j <- j + 1L
          if (j == m) {
            found <- c(found, i - m)
            st[[length(st) + 1]] <- list(i = i, j = j, found = found, cmp = cmp, res = "found",
              msg = sprintf("Full match at index <b>%d</b>. Continue with j = lps[%d] = %d to catch overlapping matches.", i - m, m - 1, lps[m]))
            j <- lps[m]
          } else {
            st[[length(st) + 1]] <- list(i = i, j = j, found = found, cmp = cmp, res = "ok",
              msg = sprintf("t[%d] = '%s' matches p[%d] \u2192 j = %d.", i - 1, t[i], j - 1, j))
          }
        } else {
          st[[length(st) + 1]] <- list(i = i, j = 0, found = found, cmp = cmp, res = "bad",
            msg = sprintf("t[%d] = '%s' \u2260 p[0] \u2192 nothing matched; move on.", i - 1, t[i]))
        }
      }
      st[[length(st)]]$msg <- paste(st[[length(st)]]$msg, sprintf("<b>Done: %d comparison(s) for n = %d, m = %d. Matches at [%s].</b>", cmp, n, m, paste(found, collapse = ", ")))
      st
    })
    kmp <- stepper_server(input, output, session, "kmp", kmp_steps)
    output$kmp_viz <- renderUI({
      d <- kmp_data(); s <- kmp$cur(); t <- d$t; p <- d$p; n <- length(t); m <- length(p)
      tc <- rep("", n)
      for (f in s$found) tc[(f + 1):(f + m)] <- "found"
      if (s$i <= n) tc[s$i] <- if (s$res == "bad") "bad" else "active"
      start <- s$i - s$j + (if (s$res %in% c("ok", "found")) 1 else 0)
      if (s$res == "") start <- 1
      pc <- rep("window", m); jj <- if (s$res %in% c("ok", "found")) s$j else s$j + 1
      if (jj >= 1 && jj <= m) pc[jj] <- if (s$res == "bad") "bad" else "active"
      al <- str_aligned(p, start, n, pc)
      tagList(
        tags$div(class = "code-title", "text"), vrow(t, tc, ptr = list(i = min(s$i, n))),
        tags$div(class = "code-title", "pattern (aligned)"), vrow(al$vals, al$cls, idx = FALSE),
        kpi_row(kpi(s$cmp, "comparisons", COL$pri), kpi(s$j, "matched (j)", COL$ok), kpi(length(s$found), "matches", COL$warn)),
        explain(s$msg))
    })

    # ── Rabin–Karp ─────────────────────────────────────────────────────────
    rk_steps <- reactive({
      t <- str_chars(input$rk_t, 24); p <- str_chars(input$rk_p, 6); M <- as.numeric(input$rk_mod %||% 13)
      n <- length(t); m <- length(p)
      validate(need(m >= 1 && n >= m, "Enter a text at least as long as the pattern."))
      B <- 31; ord <- function(ch) utf8ToInt(ch) %% 1000
      hmod <- function(v) { h <- 0; for (x in v) h <- (h * B + ord(x)) %% M; h }
      top <- 1; for (k in seq_len(m - 1)) top <- (top * B) %% M
      hp <- hmod(p); ht <- hmod(t[1:m])
      st <- list(); spur <- 0L; hits <- integer(0)
      for (i in 1:(n - m + 1)) {
        win <- t[i:(i + m - 1)]; same <- ht == hp; real <- same && all(win == p)
        if (same && !real) spur <- spur + 1L
        if (real) hits <- c(hits, i - 1)
        msg <- sprintf("Window %d '%s': hash %s vs pattern hash %s. %s", i - 1, paste(win, collapse = ""), format(ht, scientific = FALSE), format(hp, scientific = FALSE),
          if (real) "<b>Hashes equal and the characters agree \u2192 match.</b>"
          else if (same) "<b>Hashes equal but the characters differ \u2192 a spurious hit (collision).</b> This is why you always confirm."
          else "Different hashes \u2192 skip without comparing characters.")
        st[[length(st) + 1]] <- list(i = i, ht = ht, hp = hp, state = if (real) "found" else if (same) "bad" else "window", spur = spur, hits = hits, msg = msg)
        if (i + m <= n) ht <- (((ht - ord(t[i]) * top) %% M) * B + ord(t[i + m])) %% M
      }
      st[[length(st)]]$msg <- paste(st[[length(st)]]$msg, sprintf("<b>%d match(es), %d spurious hit(s) with modulus %s.</b> A larger modulus makes collisions rare.", length(hits), spur, format(M, big.mark = ",", scientific = FALSE)))
      st
    })
    rk <- stepper_server(input, output, session, "rk", rk_steps)
    output$rk_viz <- renderUI({
      t <- str_chars(input$rk_t, 24); p <- str_chars(input$rk_p, 6); s <- rk$cur(); m <- length(p)
      tc <- rep("", length(t))
      for (h in s$hits) tc[(h + 1):(h + m)] <- "found"
      tc[s$i:(s$i + m - 1)] <- s$state
      tagList(
        tags$div(class = "code-title", "text"), vrow(t, tc, ptr = list(i = s$i)),
        kpi_row(kpi(format(s$ht, scientific = FALSE), "window hash", COL$pri), kpi(format(s$hp, scientific = FALSE), "pattern hash", COL$sec),
                kpi(s$spur, "spurious hits", COL$err)),
        explain(s$msg))
    })

    # ── Z-algorithm ────────────────────────────────────────────────────────
    z_steps <- reactive({
      s <- str_chars(input$z_s, 20); n <- length(s)
      validate(need(n >= 2, "Enter at least 2 characters."))
      z <- rep(NA_integer_, n); z[1] <- 0L; l <- 0L; r <- 0L    # 0-based l, r (r exclusive)
      st <- list(list(i = 1, z = z, l = 0, r = 0, msg = "z[i] = length of the longest substring starting at i that is also a prefix of s. The Z-box [l, r) is the right-most prefix copy found so far."))
      for (i0 in 1:(n - 1)) {
        i <- i0 + 1; zi <- 0L; reused <- FALSE
        if (i0 < r) { zi <- min(r - i0, z[i0 - l + 1]); reused <- TRUE }
        start <- zi
        while (i0 + zi < n && s[zi + 1] == s[i0 + zi + 1]) zi <- zi + 1L
        z[i] <- zi
        moved <- FALSE
        if (i0 + zi > r) { l <- i0; r <- i0 + zi; moved <- TRUE }
        st[[length(st) + 1]] <- list(i = i, z = z, l = l, r = r,
          msg = sprintf("i = %d: %s%s <b>z[%d] = %d</b>.%s", i0,
            if (reused) sprintf("inside the Z-box, so start from min(r \u2212 i, z[i \u2212 l]) = %d without comparing. ", start) else "outside the Z-box, so compare from scratch. ",
            if (zi > start) sprintf("Extended by %d new comparison(s).", zi - start) else "No extension.", i0, zi,
            if (moved) sprintf(" The Z-box moves to [%d, %d).", l, r) else ""))
      }
      st[[length(st)]]$msg <- paste(st[[length(st)]]$msg, "<b>Done.</b> With s = pattern + '$' + text, every z[i] equal to the pattern length marks a match.")
      st
    })
    zz <- stepper_server(input, output, session, "z", z_steps)
    output$z_viz <- renderUI({
      s <- str_chars(input$z_s, 20); st <- zz$cur(); n <- length(s)
      cl <- rep("", n)
      if (st$r > st$l) cl[(st$l + 1):st$r] <- "window"
      cl[st$i] <- "active"
      zc <- ifelse(is.na(st$z), "dim", "sorted")
      m <- regexpr("$", paste(s, collapse = ""), fixed = TRUE)
      if (m > 0) zc[!is.na(st$z) & st$z == (m - 1)] <- "found"
      tagList(
        tags$div(class = "code-title", "s"), vrow(s, cl, ptr = list(i = st$i, l = if (st$r > st$l) st$l + 1 else NA)),
        tags$div(class = "code-title", "z"), vrow(ifelse(is.na(st$z), "", st$z), zc),
        explain(st$msg))
    })

    # ── Manacher ───────────────────────────────────────────────────────────
    mn_steps <- reactive({
      s <- str_chars(input$mn_s, 14)
      validate(need(length(s) >= 1, "Enter a string."))
      tt <- c("#", as.vector(rbind(s, "#"))); n <- length(tt)
      p <- rep(NA_integer_, n); c0 <- 0L; r <- 0L; best <- c(1, 0)
      st <- list()
      for (i0 in 0:(n - 1)) {
        pi <- 0L; mirror <- FALSE
        if (i0 < r) { pi <- min(r - i0, p[2 * c0 - i0 + 1]); mirror <- TRUE }
        start <- pi
        while (i0 - pi - 1 >= 0 && i0 + pi + 1 < n && tt[i0 - pi] == tt[i0 + pi + 2]) pi <- pi + 1L
        p[i0 + 1] <- pi
        moved <- i0 + pi > r
        if (moved) { c0 <- i0; r <- i0 + pi }
        if (pi > best[2]) best <- c(i0 + 1, pi)
        st[[length(st) + 1]] <- list(i = i0 + 1, p = p, c = c0 + 1, r = r + 1, best = best,
          msg = sprintf("Centre %d ('%s'): %s%s radius <b>%d</b>%s.", i0, tt[i0 + 1],
            if (mirror) sprintf("its mirror %d gives a free start of %d. ", 2 * c0 - i0, start) else "",
            if (pi > start) sprintf("Expanded %d more \u2192", pi - start) else "No expansion \u2192", pi,
            if (moved) sprintf("; the right edge moves to %d", r) else ""))
      }
      b <- st[[length(st)]]$best; i0 <- b[1] - 1; rad <- b[2]
      pal <- paste(s[seq_along(s) > (i0 - rad) / 2 & seq_along(s) <= (i0 + rad) / 2], collapse = "")
      st[[length(st)]]$msg <- paste(st[[length(st)]]$msg, sprintf("<b>Longest palindrome: '%s' (length %d).</b> The right edge only moves forward, so the whole scan is O(n).", pal, rad))
      st
    })
    mn <- stepper_server(input, output, session, "mn", mn_steps)
    output$mn_viz <- renderUI({
      s <- str_chars(input$mn_s, 14); st <- mn$cur()
      tt <- c("#", as.vector(rbind(s, "#"))); n <- length(tt)
      cl <- ifelse(tt == "#", "dim", "")
      rad <- st$p[st$i]
      if (!is.na(rad) && rad > 0) cl[max(1, st$i - rad):min(n, st$i + rad)] <- "window"
      b <- st$best; if (b[2] > 0) { rng <- max(1, b[1] - b[2]):min(n, b[1] + b[2]); cl[rng][cl[rng] != "window"] <- "found" }
      cl[st$i] <- "active"
      tagList(
        tags$div(class = "code-title", "s with separators (#)"), vrow(tt, cl, ptr = list(i = st$i, c = st$c)),
        tags$div(class = "code-title", "radius p[i]"), vrow(ifelse(is.na(st$p), "", st$p), ifelse(is.na(st$p), "dim", "sorted"), idx = FALSE),
        explain(st$msg))
    })

    # ── Race ───────────────────────────────────────────────────────────────
    race <- reactive({
      ns_ <- seq(20, input$race_n %||% 200, by = 20); m <- min(input$race_m %||% 12, 40)
      naive <- vapply(ns_, function(n) { if (n < m) return(0); (n - m + 1) * m }, numeric(1))
      kmp <- vapply(ns_, function(n) {
        t <- rep("a", n); p <- c(rep("a", m - 1), "b"); lps <- integer(m); k <- 0L
        if (m > 1) for (i in 2:m) { while (k > 0 && p[i] != p[k + 1]) k <- lps[k]; if (p[i] == p[k + 1]) k <- k + 1L; lps[i] <- k }
        j <- 0L; c <- 0
        for (i in seq_len(n)) { while (j > 0 && t[i] != p[j + 1]) { c <- c + 1; j <- lps[j] }; c <- c + 1; if (t[i] == p[j + 1]) j <- j + 1L; if (j == m) j <- lps[m] }
        c }, numeric(1))
      list(n = ns_, naive = naive, kmp = kmp, m = m)
    })
    output$race_plot <- renderPlotly({
      r <- race()
      plot_ly(x = r$n, y = r$naive, type = "scatter", mode = "lines+markers", name = "naive", line = list(color = COL$err), marker = list(color = COL$err), height = 250) %>%
        add_trace(y = r$kmp, name = "KMP", line = list(color = COL$ok), marker = list(color = COL$ok)) %>%
        dsa_layout(xt = "text length n", yt = "character comparisons")
    })
    output$race_note <- renderUI({
      r <- race(); k <- length(r$n)
      explain(sprintf("At n = %d the naive scan makes <b>%s</b> comparisons (it re-reads %d characters at every start); KMP makes <b>%s</b>, under 2n. Raise m to widen the gap.",
                      r$n[k], format(r$naive[k], big.mark = ","), r$m, format(r$kmp[k], big.mark = ",")))
    })

    quiz_server(input, output, session, topic = "strings", progress = progress, questions = list(
      list(q = "The KMP failure value lps[i] is the length of…",
           opts = c("The longest palindrome ending at i", "The longest proper prefix of p[0..i] that is also its suffix", "The number of matches so far", "The distance to the next mismatch"), ans = 2,
           why = "It is the longest border: a proper prefix that also ends at i. After a mismatch that much of the pattern is still matched."),
      list(q = "Why does KMP never move the text pointer backwards?",
           opts = c("It hashes the text", "The failure table says how much of the pattern still matches after a mismatch", "It sorts the pattern first", "It only works on binary strings"), ans = 2,
           why = "The characters already matched are known, so the pattern shifts instead of the text being re-read."),
      list(q = "Rabin\u2013Karp finds equal hashes for a window. What must it do next?",
           opts = c("Report a match immediately", "Compare the characters to rule out a collision", "Rehash with a new base", "Skip the next m windows"), ans = 2,
           why = "Different strings can share a hash modulo M. A character check (or a very large random modulus) removes false positives."),
      list(q = "Which input makes the naive search take about n\u00B7m comparisons?",
           opts = c("text = abcdef\u2026, pattern = xyz", "text = aaaa\u2026a, pattern = aa\u2026ab", "Any text with a match at index 0", "An empty pattern"), ans = 2,
           why = "Each start matches m \u2212 1 characters before failing on the final b."),
      list(q = "With s = pattern + '$' + text, a position i in the text part with z[i] equal to the pattern length means…",
           opts = c("The text has a palindrome at i", "The pattern occurs in the text at that position", "A hash collision", "The Z-box is empty"), ans = 2,
           why = "z[i] counts how far s[i..] agrees with the prefix, which is the pattern; '$' stops it from running past the pattern."),
      list(q = "Manacher inserts '#' between characters so that…",
           opts = c("Hashing is faster", "Odd and even length palindromes are handled by the same centre loop", "The string is sorted", "Collisions are avoided"), ans = 2,
           why = "Every palindrome in the transformed string has odd length, centred on a character or on a '#'.")
    ))
  })
}
