# R/answers.R - the answer library: reusable answers from past bids (Write > Answer library, Section drafts, Outcomes)
#   * when a result (won or lost) is recorded, that bid's latest answers are added, tagged with the result
#   * Section drafts shows the most similar past answers for each question, winning ones first
#   * "Draft with Claude" is given the two best winning answers as examples of our wording

latest_library <- function(df = store_read("answer_library")) { d <- latest_by(df, "snippet_id"); d[!is_true_vec(d$deleted), , drop = FALSE] }

similar_answers <- function(question, lib = latest_library(), n = 5, tags = "") {
  if (!nrow(lib)) return(lib)
  qw <- key_words(c(question, tags))
  lib$score <- vapply(seq_len(nrow(lib)), function(i) length(intersect(qw, key_words(c(lib$question[i], lib$tags[i], substr(lib$text[i], 1, 600))))), 1L)
  lib <- lib[lib$score > 0, , drop = FALSE]
  rank <- c(won = 1, general = 2, lost = 3)
  lib[order(rank[lib$result] %|% 2, -lib$score, -num(lib$reuse_count)), , drop = FALSE][seq_len(min(n, nrow(lib))), , drop = FALSE]
}

# Add a finished bid's answers (latest version of each) with its result; a later result updates them
add_project_answers_to_library <- function(project_id, result, user) {
  pr <- store_read("projects"); prj <- pr[pr$project_id == project_id, , drop = FALSE]; if (!nrow(prj)) return(0)
  p <- store_read("programmes"); prog <- p[p$programme_id == prj$programme_id, , drop = FALSE]
  a <- store_read("answers"); a <- a[a$project_id == project_id & nzchar(trimws(a$text)), , drop = FALSE]
  if (!nrow(a)) return(0)
  a <- a[order(num(a$version)), , drop = FALSE]; a <- a[!duplicated(paste(a$set_id, a$question_no), fromLast = TRUE), , drop = FALSE]
  q <- store_read("question_sets"); lib <- latest_library()
  res <- if (result %in% c("won", "lost")) result else "general"
  rows <- lapply(seq_len(nrow(a)), function(i) {
    old <- lib[lib$project_id == project_id & lib$set_id == a$set_id[i] & lib$question_no == a$question_no[i], , drop = FALSE]
    qt <- q$question[q$set_id == a$set_id[i] & q$question_no == a$question_no[i]][1] %||% ""
    data.frame(snippet_id = old$snippet_id[1] %||% new_id("snip"), project_id = project_id, programme_id = prj$programme_id,
      set_id = a$set_id[i], question_no = a$question_no[i], question = if (is.na(qt)) "" else qt, text = a$text[i], words = word_count(a$text[i]),
      tags = old$tags[1] %||% paste(c(prog$category[1], split_list(prog$themes[1])[1:2]), collapse = "; "), result = res,
      funder = prog$funder[1] %||% "", added_by = old$added_by[1] %||% user, added_at = old$added_at[1] %||% now_ts(),
      reuse_count = old$reuse_count[1] %||% "0", updated_at = now_ts(), deleted = "FALSE", stringsAsFactors = FALSE)
  })
  d <- do.call(rbind, rows); d$tags <- gsub("; NA|NA; ", "", d$tags)
  store_append("answer_library", d, user = user)
  nrow(d)
}
