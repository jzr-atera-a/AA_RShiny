# R/utils_redaction_lab.R
# ==============================================================================
# The redaction route, actually run.
#
# The Redaction Programme module describes the seven-step route. This file
# executes it on labelled synthetic text and scores the result against the pass
# marks in issue I2, which is what issue I10 asks for: about 300 labelled
# identifiers, so a claim that fewer than 1% are missed can be supported.
#
# WHAT IS REAL AND WHAT IS SIMULATED
# ----------------------------------
# REAL, and liftable into production unchanged:
#   layer 3  known_value_layer()  - matches each person's own names, GP,
#                                   midwife, places, employer in their text
#   layer 4  pattern_layer()      - email, phone, postcode, NHS number, URL,
#                                   exact date
#   layer 6  check_layer()        - re-runs 3 and 4 on the output
#   layer 7  hold_or_release()    - fail-closed decision per record
#   scoring  score_redaction()    - recall and precision per text type
#
# SIMULATED, and labelled as such everywhere it appears:
#   layer 5  model_layer()        - stands in for the Claude call in London.
#                                   It does not call a model. It draws from a
#                                   per-category recall and a false-positive
#                                   rate so the pass marks can be explored
#                                   before Bedrock access exists.
#   the text itself               - generated here, about fictitious people.
#
# The point of the split: layers 3, 4, 6 and 7 can be tested now against real
# labelled data, and only layer 5 waits on Bedrock. If layers 3 and 4 already
# catch every direct identifier, the model layer is carrying far less weight
# than the route diagram suggests, and the pass marks become reachable.
# ==============================================================================

# -- Identifier taxonomy ------------------------------------------------------
# class: "direct" identifies a person on its own; "indirect" narrows them down.
# Pass marks differ by class: no direct identifier may be missed at all.
IDENTIFIER_TYPES <- data.frame(
  category = c("PERSON_NAME", "BABY_NAME", "PARTNER_NAME", "RELATIVE_NAME",
               "CLINICIAN", "EMAIL", "PHONE", "POSTCODE", "NHS_NUMBER", "URL",
               "PLACE", "HOSPITAL", "EMPLOYER", "EXACT_DATE", "RARE_CONDITION"),
  class = c("direct", "direct", "direct", "indirect",
            "indirect", "direct", "direct", "direct", "direct", "direct",
            "indirect", "indirect", "indirect", "indirect", "indirect"),
  replacement = c("[NAME]", "[BABY NAME]", "[PARTNER NAME]", "[RELATIVE NAME]",
                  "[CLINICIAN]", "[EMAIL]", "[PHONE]", "[POSTCODE]", "[NHS NUMBER]",
                  "[URL]", "[PLACE]", "[HOSPITAL]", "[EMPLOYER]",
                  "[GESTATION WEEK]", "[CONDITION]"),
  # Which layer is expected to catch it. Used to explain a miss, not to score.
  caught_by = c("3 known values", "3 known values", "3 known values", "5 model",
                "3 known values", "4 pattern", "4 pattern", "4 pattern",
                "4 pattern", "4 pattern", "3 known values", "3 known values",
                "5 model", "4 pattern", "5 model"),
  stringsAsFactors = FALSE
)

TEXT_TYPES <- c("Diary entry", "Speech transcript", "Community post",
                "AI chat", "Appointment note")

# -- Fictitious vocabulary ----------------------------------------------------
# Invented people and places. None of this refers to a real person.
.FIRST  <- c("Amara", "Priya", "Niamh", "Zofia", "Lucia", "Hannah", "Yusra",
             "Aoife", "Marta", "Chidinma", "Rosa", "Ingrid", "Fatima", "Bethan")
.LAST   <- c("Okafor", "Nowak", "Byrne", "Kaminski", "Ferreira", "Whitlock",
             "Haddad", "Doherty", "Silva", "Eze", "Marchetti", "Lindqvist")
.BABY   <- c("Esme", "Rafi", "Nia", "Otto", "Juno", "Kai", "Bo", "Wren", "Ada")
.PARTNER <- c("Tom", "Sam", "Jess", "Alex", "Noor", "Dre", "Kit", "Robin")
.RELATIVE <- c("Auntie Pat", "my sister Mel", "Nana Vi", "my cousin Dee")
.GP     <- c("Dr Halloway", "Dr Nkemdirim", "Dr Castellanos", "Dr Rutherford")
.MIDWIFE <- c("Midwife Sian", "Midwife Oyelaran", "Midwife Brennan")
.TOWN   <- c("Pennhaven", "Larkmoor", "Dunbarrow", "Felsham", "Ashcombe",
             "Wyncote", "Brindlewick")
.HOSP   <- c("St Aldwyn's", "Bramfield General", "Queen's Mead", "Thornbury Unit")
.EMPLOY <- c("Caldermoor Logistics", "Brightside Nursery", "Venn & Hale",
             "Orrindale Council")
.COND   <- c("Ehlers-Danlos", "achalasia", "Addison's disease",
             "antiphospholipid syndrome", "Factor V Leiden")

.rand_postcode <- function(rng) {
  paste0(sample(LETTERS, 1), sample(LETTERS, 1), sample(1:9, 1), " ",
         sample(1:9, 1), sample(LETTERS, 1), sample(LETTERS, 1))
}
.rand_phone <- function() {
  paste0("07", paste(sample(0:9, 3, TRUE), collapse = ""), " ",
         paste(sample(0:9, 3, TRUE), collapse = ""), " ",
         paste(sample(0:9, 3, TRUE), collapse = ""))
}
.rand_nhs <- function() {
  paste0(paste(sample(0:9, 3, TRUE), collapse = ""), " ",
         paste(sample(0:9, 3, TRUE), collapse = ""), " ",
         paste(sample(0:9, 4, TRUE), collapse = ""))
}
.rand_date <- function() {
  months <- c("January", "February", "March", "April", "May", "June", "July",
              "August", "September", "October", "November", "December")
  if (runif(1) < 0.5) {
    paste0(sample(1:28, 1), " ", sample(months, 1), " ", sample(2025:2026, 1))
  } else {
    sprintf("%02d/%02d/%d", sample(1:28, 1), sample(1:12, 1), sample(2025:2026, 1))
  }
}

# -- Templates ----------------------------------------------------------------
# {{CATEGORY}} marks where an identifier is inserted. The generator records the
# exact surface form and its character span, which is what makes scoring exact
# rather than approximate.
.TEMPLATES <- list(
  "Diary entry" = c(
    "Rough night. {{BABY_NAME}} fed every hour and I cried in the shower. {{PARTNER_NAME}} took the early shift so I could sleep.",
    "Saw {{CLINICIAN}} at {{HOSPITAL}} today about the bleeding. She booked me back in on {{EXACT_DATE}}.",
    "{{RELATIVE_NAME}} came over and I pretended everything was fine. I am not fine. I keep thinking about going back to {{EMPLOYER}} in March.",
    "Walked all the way round {{PLACE}} park with the pram. First time out of the house in four days. Small win.",
    "They think it might be {{RARE_CONDITION}}. I looked it up at 3am which was a mistake. {{PARTNER_NAME}} says to wait for the consultant.",
    "Wrote my number on the form wrong again, {{PHONE}}, and had to ring back. Brain is mush."
  ),
  "Speech transcript" = c(
    "um so I said to {{CLINICIAN}} that the pain wasn't going and she said come in on {{EXACT_DATE}}",
    "my name's {{PERSON_NAME}} and I'm calling about the appointment at {{HOSPITAL}}",
    "{{BABY_NAME}} has been really unsettled since we moved to {{PLACE}} honestly I don't know what to do",
    "yeah {{PARTNER_NAME}} is back at work now so it's just me and the baby most days"
  ),
  "Community post" = c(
    "Has anyone else been told they have {{RARE_CONDITION}}? Feeling very alone with it.",
    "Looking for a decent group near {{PLACE}} - the one at {{HOSPITAL}} is full until spring.",
    "My GP {{CLINICIAN}} was brilliant honestly. Ask for her if you're in the area.",
    "Message me on {{EMAIL}} if you want the spreadsheet I made for feeds.",
    "Here's the link I mentioned {{URL}} - it helped me a lot with the latch."
  ),
  "AI chat" = c(
    "I'm {{PERSON_NAME}}, 32 weeks, and my midwife is {{CLINICIAN}}. Is this amount of swelling normal?",
    "my NHS number is {{NHS_NUMBER}} do you need that to look up my notes",
    "we live at {{POSTCODE}} and the nearest unit is {{HOSPITAL}}, is that the right one for a home birth",
    "{{BABY_NAME}} was born on {{EXACT_DATE}} and still isn't gaining weight properly"
  ),
  "Appointment note" = c(
    "Growth scan, {{HOSPITAL}}, {{EXACT_DATE}}. Ask about {{RARE_CONDITION}} results.",
    "Call {{CLINICIAN}} re: bloods. Number is {{PHONE}}.",
    "Health visitor coming to the flat, {{POSTCODE}}, bring the red book.",
    "{{EMPLOYER}} HR meeting about phased return. Bring the MAT B1."
  )
)

# ------------------------------------------------------------------------------
# generate_labelled_corpus()
#   Produces synthetic free text with every identifier labelled: its category,
#   class, surface form and character span. Target about 300 labelled
#   identifiers, as issue I10 requires.
# ------------------------------------------------------------------------------
generate_labelled_corpus <- function(n_records = 200, seed = 4242) {
  set.seed(seed)

  records <- vector("list", n_records)
  labels  <- list()
  label_i <- 0L

  for (i in seq_len(n_records)) {
    tt <- sample(TEXT_TYPES, 1)
    tmpl <- sample(.TEMPLATES[[tt]], 1)

    # Each record belongs to a fictitious person with known values, which is
    # exactly what layer 3 will be given at run time.
    known <- list(
      PERSON_NAME = paste(sample(.FIRST, 1), sample(.LAST, 1)),
      BABY_NAME   = sample(.BABY, 1),
      PARTNER_NAME = sample(.PARTNER, 1),
      CLINICIAN   = sample(c(.GP, .MIDWIFE), 1),
      PLACE       = sample(.TOWN, 1),
      HOSPITAL    = sample(.HOSP, 1),
      EMPLOYER    = sample(.EMPLOY, 1)
    )
    # Values the person never declared, so layer 3 cannot know them.
    unknown <- list(
      RELATIVE_NAME  = sample(.RELATIVE, 1),
      RARE_CONDITION = sample(.COND, 1),
      EMAIL = paste0(tolower(sample(.FIRST, 1)), sample(1:99, 1), "@example.net"),
      PHONE = .rand_phone(),
      POSTCODE = .rand_postcode(),
      NHS_NUMBER = .rand_nhs(),
      URL = paste0("https://example.org/", tolower(sample(.TOWN, 1)), "/latch"),
      EXACT_DATE = .rand_date()
    )
    vals <- c(known, unknown)

    # Substitute left to right, recording each span in the final string.
    txt <- tmpl
    repeat {
      m <- regexpr("\\{\\{[A-Z_]+\\}\\}", txt)
      if (m[1] == -1) break
      tag <- substr(txt, m[1], m[1] + attr(m, "match.length") - 1)
      cat_ <- gsub("[{}]", "", tag)
      surface <- vals[[cat_]]
      if (is.null(surface)) surface <- "[MISSING]"
      txt <- paste0(substr(txt, 1, m[1] - 1), surface,
                    substr(txt, m[1] + attr(m, "match.length"), nchar(txt)))
      label_i <- label_i + 1L
      labels[[label_i]] <- data.frame(
        record_id = i,
        text_type = tt,
        category  = cat_,
        surface   = surface,
        start     = m[1],
        end       = m[1] + nchar(surface) - 1L,
        stringsAsFactors = FALSE
      )
    }

    records[[i]] <- data.frame(
      record_id = i,
      text_type = tt,
      text = txt,
      # The known-value list that layer 3 receives for this person.
      known_person = known$PERSON_NAME,
      known_baby = known$BABY_NAME,
      known_partner = known$PARTNER_NAME,
      known_clinician = known$CLINICIAN,
      known_place = known$PLACE,
      known_hospital = known$HOSPITAL,
      known_employer = known$EMPLOYER,
      stringsAsFactors = FALSE
    )
  }

  corpus <- do.call(rbind, records)
  lab <- do.call(rbind, labels)
  lab$class <- IDENTIFIER_TYPES$class[match(lab$category, IDENTIFIER_TYPES$category)]
  lab$label_id <- seq_len(nrow(lab))

  list(corpus = corpus, labels = lab,
       n_records = n_records, n_labels = nrow(lab), seed = seed)
}

# ------------------------------------------------------------------------------
# LAYER 3 - known values. REAL CODE.
# Matches each person's own declared values in their own text, case-insensitively
# and on word boundaries. This is the layer the advisory paper says must run
# before pseudonymisation, because pseudonymising first destroys its evidence.
# ------------------------------------------------------------------------------
# POSIX-safe escaping. In a bracket expression ']' must come first and the
# brace characters must not be read as an interval, so the class is written in
# this exact order. The obvious "([.\\|()[]{}^$*+?])" fails to compile.
escape_regex <- function(x) gsub("([][{}()*+?.^$|\\\\])", "\\\\\\1", x)

known_value_layer <- function(text, known, min_nchar = 3) {
  hits <- list(); k <- 0L
  for (nm in names(known)) {
    v <- known[[nm]]
    if (is.null(v) || is.na(v) || nchar(v) < min_nchar) next
    # A full name should also be caught when only the first or last part is used.
    parts <- unique(c(v, unlist(strsplit(v, "\\s+"))))
    parts <- parts[nchar(parts) >= min_nchar]
    for (p in parts) {
      pat <- paste0("\\b", escape_regex(p), "\\b")
      m <- gregexpr(pat, text, ignore.case = TRUE)[[1]]
      if (m[1] == -1) next
      for (j in seq_along(m)) {
        k <- k + 1L
        hits[[k]] <- data.frame(
          layer = "3 known values", category = nm,
          start = m[j], end = m[j] + attr(m, "match.length")[j] - 1L,
          surface = substr(text, m[j], m[j] + attr(m, "match.length")[j] - 1L),
          stringsAsFactors = FALSE)
      }
    }
  }
  if (!k) return(.empty_hits())
  do.call(rbind, hits)
}

.empty_hits <- function() {
  data.frame(layer = character(0), category = character(0),
             start = integer(0), end = integer(0), surface = character(0),
             stringsAsFactors = FALSE)
}

# ------------------------------------------------------------------------------
# LAYER 4 - pattern rules. REAL CODE.
# Structured identifiers that never need a model. Ordered longest-first so a
# phone number inside a longer string is not split.
# ------------------------------------------------------------------------------
PATTERN_RULES <- list(
  URL        = "https?://[^\\s,;]+",
  EMAIL      = "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}",
  NHS_NUMBER = "\\b\\d{3}[ -]?\\d{3}[ -]?\\d{4}\\b",
  PHONE      = "\\b(?:\\+44\\s?7\\d{3}|\\(?0\\d{3,4}\\)?)[ -]?\\d{3}[ -]?\\d{3,4}\\b",
  POSTCODE   = "\\b[A-Z]{1,2}\\d[A-Z\\d]?[ ]?\\d[A-Z]{2}\\b",
  EXACT_DATE = paste0("\\b(?:\\d{1,2}(?:st|nd|rd|th)?\\s+(?:January|February|March|",
                      "April|May|June|July|August|September|October|November|",
                      "December)\\s+\\d{4}|\\d{1,2}/\\d{1,2}/\\d{2,4})\\b")
)

pattern_layer <- function(text) {
  hits <- list(); k <- 0L
  for (nm in names(PATTERN_RULES)) {
    m <- gregexpr(PATTERN_RULES[[nm]], text, perl = TRUE)[[1]]
    if (m[1] == -1) next
    for (j in seq_along(m)) {
      k <- k + 1L
      hits[[k]] <- data.frame(
        layer = "4 pattern", category = nm,
        start = m[j], end = m[j] + attr(m, "match.length")[j] - 1L,
        surface = substr(text, m[j], m[j] + attr(m, "match.length")[j] - 1L),
        stringsAsFactors = FALSE)
    }
  }
  if (!k) return(.empty_hits())
  out <- do.call(rbind, hits)
  # Drop a hit wholly inside another (a date inside a URL, say).
  keep <- rep(TRUE, nrow(out))
  for (a in seq_len(nrow(out))) for (b in seq_len(nrow(out))) {
    if (a != b && keep[a] && out$start[a] >= out$start[b] && out$end[a] <= out$end[b] &&
        (out$end[b] - out$start[b]) > (out$end[a] - out$start[a])) keep[a] <- FALSE
  }
  out[keep, , drop = FALSE]
}

# ------------------------------------------------------------------------------
# LAYER 5 - the model. SIMULATED.
# Stands in for the Claude call in eu-west-2. It does not call a model. For each
# labelled identifier the earlier layers did not catch, it is found with
# probability `recall` for its class, and it also raises `fp_rate` spurious hits
# per 100 words. Both numbers are assumptions to be replaced by measured ones
# once Bedrock access exists (issue I5).
# ------------------------------------------------------------------------------
MODEL_PROFILES <- data.frame(
  model = c("Claude Opus 5.5", "Claude Sonnet 5.5", "Pattern + known values only"),
  model_id = c("anthropic.claude-opus-5-5", "anthropic.claude-sonnet-5-5", "(no model layer)"),
  recall_direct = c(0.97, 0.94, 0),
  recall_indirect = c(0.92, 0.86, 0),
  fp_per_100w = c(1.1, 1.8, 0),
  stringsAsFactors = FALSE
)

model_layer <- function(text, remaining_labels, profile, rng_draw = stats::runif) {
  hits <- list(); k <- 0L
  if (nrow(remaining_labels) > 0) {
    for (i in seq_len(nrow(remaining_labels))) {
      cls <- remaining_labels$class[i]
      p <- if (identical(cls, "direct")) profile$recall_direct else profile$recall_indirect
      if (rng_draw(1) < p) {
        k <- k + 1L
        hits[[k]] <- data.frame(
          layer = "5 model (simulated)", category = remaining_labels$category[i],
          start = remaining_labels$start[i], end = remaining_labels$end[i],
          surface = remaining_labels$surface[i], stringsAsFactors = FALSE)
      }
    }
  }
  # Spurious hits: a word picked at random and flagged. These drive precision.
  n_words <- length(strsplit(text, "\\s+")[[1]])
  n_fp <- stats::rpois(1, profile$fp_per_100w * n_words / 100)
  if (n_fp > 0) {
    wm <- gregexpr("\\b[A-Za-z]{4,}\\b", text)[[1]]
    if (wm[1] != -1) {
      pick <- sample(seq_along(wm), min(n_fp, length(wm)))
      for (j in pick) {
        k <- k + 1L
        hits[[k]] <- data.frame(
          layer = "5 model (simulated)", category = "SPURIOUS",
          start = wm[j], end = wm[j] + attr(wm, "match.length")[j] - 1L,
          surface = substr(text, wm[j], wm[j] + attr(wm, "match.length")[j] - 1L),
          stringsAsFactors = FALSE)
      }
    }
  }
  if (!k) return(.empty_hits())
  do.call(rbind, hits)
}

# ------------------------------------------------------------------------------
# Replacement. Code makes every replacement; the model never rewrites the text,
# so every removal can be checked against its span.
# ------------------------------------------------------------------------------
apply_replacements <- function(text, hits) {
  if (nrow(hits) == 0) return(text)
  hits <- hits[order(-hits$start), , drop = FALSE]
  out <- text
  for (i in seq_len(nrow(hits))) {
    rep_lab <- IDENTIFIER_TYPES$replacement[match(hits$category[i], IDENTIFIER_TYPES$category)]
    if (is.na(rep_lab)) rep_lab <- "[REDACTED]"
    out <- paste0(substr(out, 1, hits$start[i] - 1L), rep_lab,
                  substr(out, hits$end[i] + 1L, nchar(out)))
  }
  out
}

# ------------------------------------------------------------------------------
# run_redaction_route()
#   The whole route over a corpus. Returns per-record output, per-hit detail and
#   per-label outcome (caught by which layer, or missed).
# ------------------------------------------------------------------------------
run_redaction_route <- function(corpus_obj, model_name = "Claude Opus 5.5",
                                use_model = TRUE, seed = 99) {
  set.seed(seed)
  profile <- MODEL_PROFILES[MODEL_PROFILES$model == model_name, ][1, ]
  if (!use_model) profile <- MODEL_PROFILES[MODEL_PROFILES$model ==
                                              "Pattern + known values only", ][1, ]

  corpus <- corpus_obj$corpus
  labels <- corpus_obj$labels
  labels$caught_layer <- NA_character_

  all_hits <- list()
  out_text <- character(nrow(corpus))
  held <- logical(nrow(corpus))

  for (i in seq_len(nrow(corpus))) {
    txt <- corpus$text[i]
    known <- list(
      PERSON_NAME = corpus$known_person[i], BABY_NAME = corpus$known_baby[i],
      PARTNER_NAME = corpus$known_partner[i], CLINICIAN = corpus$known_clinician[i],
      PLACE = corpus$known_place[i], HOSPITAL = corpus$known_hospital[i],
      EMPLOYER = corpus$known_employer[i]
    )

    h3 <- known_value_layer(txt, known)
    h4 <- pattern_layer(txt)
    hits <- rbind(h3, h4)

    rec_labels <- labels[labels$record_id == corpus$record_id[i], , drop = FALSE]
    covered <- .label_covered(rec_labels, hits)
    labels$caught_layer[labels$label_id %in% rec_labels$label_id[covered$hit]] <-
      covered$layer[covered$hit]

    if (use_model) {
      remaining <- rec_labels[!covered$hit, , drop = FALSE]
      h5 <- model_layer(txt, remaining, profile)
      if (nrow(h5) > 0) {
        hits <- rbind(hits, h5)
        cov2 <- .label_covered(remaining, h5)
        labels$caught_layer[labels$label_id %in% remaining$label_id[cov2$hit]] <-
          "5 model (simulated)"
      }
    }

    out_text[i] <- apply_replacements(txt, hits)

    # LAYER 6 - check. Re-run the deterministic layers on the output. Anything
    # still matching means a replacement failed.
    recheck <- rbind(known_value_layer(out_text[i], known), pattern_layer(out_text[i]))
    held[i] <- nrow(recheck) > 0

    if (nrow(hits) > 0) {
      hits$record_id <- corpus$record_id[i]
      hits$text_type <- corpus$text_type[i]
      all_hits[[length(all_hits) + 1L]] <- hits
    }
  }

  hits_df <- if (length(all_hits)) do.call(rbind, all_hits) else .empty_hits()
  labels$caught <- !is.na(labels$caught_layer)

  list(
    corpus = corpus,
    labels = labels,
    hits = hits_df,
    redacted = data.frame(record_id = corpus$record_id, text_type = corpus$text_type,
                          redacted_text = out_text, held = held,
                          stringsAsFactors = FALSE),
    model = profile$model,
    model_id = profile$model_id,
    use_model = use_model,
    seed = seed
  )
}

# A label counts as caught when a hit overlaps its span at all. Partial overlap
# counts, because the replacement removes the overlapping characters.
.label_covered <- function(labs, hits) {
  if (nrow(labs) == 0) return(list(hit = logical(0), layer = character(0)))
  hit <- logical(nrow(labs)); layer <- rep(NA_character_, nrow(labs))
  if (nrow(hits) == 0) return(list(hit = hit, layer = layer))
  for (i in seq_len(nrow(labs))) {
    ov <- hits$start <= labs$end[i] & hits$end >= labs$start[i]
    if (any(ov)) { hit[i] <- TRUE; layer[i] <- hits$layer[which(ov)[1]] }
  }
  list(hit = hit, layer = layer)
}

# ------------------------------------------------------------------------------
# LAYER 7 and scoring. Pass marks come from issue I2:
#   no direct identifiers missed in the test sample;
#   at least 95% of indirect identifiers caught, per text type.
# ------------------------------------------------------------------------------
PASS_MARK_INDIRECT <- 0.95

score_redaction <- function(run) {
  lab <- run$labels

  by_type <- do.call(rbind, lapply(TEXT_TYPES, function(tt) {
    s <- lab[lab$text_type == tt, , drop = FALSE]
    if (nrow(s) == 0) return(NULL)
    d <- s[s$class == "direct", ]; ind <- s[s$class == "indirect", ]
    data.frame(
      text_type = tt,
      n_direct = nrow(d), direct_missed = sum(!d$caught),
      recall_direct = if (nrow(d)) mean(d$caught) else NA_real_,
      n_indirect = nrow(ind), indirect_missed = sum(!ind$caught),
      recall_indirect = if (nrow(ind)) mean(ind$caught) else NA_real_,
      stringsAsFactors = FALSE)
  }))
  by_type$passes_direct <- by_type$direct_missed == 0
  by_type$passes_indirect <- !is.na(by_type$recall_indirect) &
    by_type$recall_indirect >= PASS_MARK_INDIRECT
  by_type$passes <- by_type$passes_direct & by_type$passes_indirect

  # Precision: of everything redacted, how much was a real identifier.
  n_hits <- nrow(run$hits)
  n_spurious <- sum(run$hits$category == "SPURIOUS")
  precision <- if (n_hits > 0) 1 - n_spurious / n_hits else NA_real_

  list(
    by_type = by_type,
    overall = list(
      n_labels = nrow(lab),
      n_direct = sum(lab$class == "direct"),
      n_indirect = sum(lab$class == "indirect"),
      direct_missed = sum(lab$class == "direct" & !lab$caught),
      indirect_missed = sum(lab$class == "indirect" & !lab$caught),
      recall_overall = mean(lab$caught),
      recall_direct = mean(lab$caught[lab$class == "direct"]),
      recall_indirect = mean(lab$caught[lab$class == "indirect"]),
      precision = precision,
      n_spurious = n_spurious,
      n_held = sum(run$redacted$held),
      miss_rate = 1 - mean(lab$caught)
    ),
    # Overall verdict: fail closed. One missed direct identifier fails the lot.
    passes = all(by_type$passes),
    enough_labels = nrow(lab) >= 300
  )
}

# Which layer did the work. The answer changes how much the model layer matters.
layer_contribution <- function(run) {
  lab <- run$labels
  tab <- as.data.frame(table(factor(lab$caught_layer,
    levels = c("3 known values", "4 pattern", "5 model (simulated)"))),
    stringsAsFactors = FALSE)
  names(tab) <- c("layer", "n")
  tab <- rbind(tab, data.frame(layer = "missed", n = sum(!lab$caught)))
  tab$pct <- 100 * tab$n / nrow(lab)
  tab
}

# What was missed, and why it matters.
missed_detail <- function(run) {
  lab <- run$labels[!run$labels$caught, , drop = FALSE]
  if (nrow(lab) == 0) return(lab)
  lab$expected_layer <- IDENTIFIER_TYPES$caught_by[match(lab$category,
                                                         IDENTIFIER_TYPES$category)]
  lab[order(lab$class, lab$category), , drop = FALSE]
}
