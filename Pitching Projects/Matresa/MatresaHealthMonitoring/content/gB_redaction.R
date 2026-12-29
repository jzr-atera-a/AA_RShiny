# content/gB_redaction.R — Free-text PII redaction
# The redaction route agreed in December 2026: seven layered steps inside Matresa's AWS account in London,
# Claude Opus 5.5 (compared with Sonnet 5.5) in-region on Bedrock, fail-closed handling, and the test design.
# Model availability checked against the AWS model cards on 22 December 2026.

MX_GROUPS$gB <- list(
  id = "gB", title = "PII Redaction", short = "PII redaction", icon = "\U0001F6E1", kicker = "Programme group B",
  lead = "How free text is made safe to reuse. Seven layered steps run inside Matresa's AWS account in London; each catches what the one before cannot. The model only <b>lists</b> what it finds, code makes the replacement, and anything that fails or cannot be checked is held back. The route is confirmed for set-up and testing; release waits for the test and Matresa's written sign-off. Since D1-D3, two points frame it: redaction is its <b>own track</b>, not on the critical path to the first model (Extract 02 held no free text, and D3's first model uses structured answers); and <b>research consent (HC-06) comes first</b>, because no field yet defines who may be analysed.",
  overview = flow("The redaction route at a glance",
    lanes = c(inp = "Input", det = "Deterministic layers", mod = "Model layer", asr = "Assurance", out = "Output"),
    nodes = list(
      N("sel", "1. Select", "agreed fields; consented users", "data", "inp", 1),
      N("drop", "2. Drop identifier columns", "names, emails, phones, GP, tokens", "guard", "det", 1),
      N("known", "3. Match known values", "each person's own names, GP, places", "process", "det", 2),
      N("pat", "4. Pattern rules", "emails, phones, postcodes, NHS no.", "process", "det", 3),
      N("llm", "5. Claude in London", "lists contextual details as typed spans", "model", "mod", 2),
      N("rep", "Code replaces spans", "the model never rewrites the text", "process", "mod", 3),
      N("chk", "6. Check", "re-run 3 and 4; human sample", "monitor", "asr", 2),
      N("hold", "Hold queue", "failures, time-outs, unchecked", "guard", "asr", 3),
      N("rel", "7. Release", "after a signed release record", "store", "out", 2)),
    edges = list(E("sel", "drop"), E("drop", "known"), E("known", "pat"), E("pat", "llm", "remaining text"), E("llm", "rep", "typed spans"),
                 E("rep", "chk"), E("chk", "rel", "passes"), E("chk", "hold", "fails", "event"), E("llm", "hold", "time-out", "event")),
    steps = list(
      S("Select what is in scope", "Only the agreed fields, for users with research consent, enter the route.", c("sel"), character(0)),
      S("Drop identifier columns", "Structured identifiers are removed by column. No model is needed and nothing can be missed.", c("sel", "drop"), c("sel>drop")),
      S("Match each person's known values", "The record already holds the user's own name, GP, midwife and appointment places. Matching them is more reliable than any model.", c("drop", "known"), c("drop>known")),
      S("Apply pattern rules", "Regular expressions catch formatted identifiers: emails, phone numbers, postcodes, NHS numbers, URLs.", c("known", "pat"), c("known>pat")),
      S("Claude finds contextual details", "A baby's or partner's name, a place mentioned in passing, a rare condition: Claude returns them as typed spans.", c("pat", "llm"), c("pat>llm")),
      S("Code makes the replacement", "Replacing spans in code means the text is never paraphrased, and every removal can be audited.", c("llm", "rep"), c("llm>rep")),
      S("Check, then hold or release", "Layers 3 and 4 run again on the output and a person reads a sample. Failures go to the hold queue; passes wait for sign-off.", c("rep", "chk", "hold", "rel"), c("rep>chk", "chk>rel", "chk>hold", "llm>hold")))),
  outcomes = list(
    list(icon = "\U0001F9F1", title = "Explain each layer", body = "Say what each of the seven steps catches and why it comes in that order."),
    list(icon = "\U0001F30D", title = "Keep data in the UK", body = "Pick a model ID that runs in-region in London and reject profiles that route abroad."),
    list(icon = "\U0001F4CF", title = "Prove it works", body = "Design a labelled test set, measure recall and precision by text type, and size the sample for the claim."),
    list(icon = "\U0001F6A7", title = "Fail closed", body = "Make sure nothing unchecked can move downstream, and that logs never hold text.")),
  status = list(
    list(state = "Done", text = "Route confirmed for set-up and testing (22 December)."),
    list(state = "Done", text = "Opus 5.5 and Sonnet 5.5 listed by AWS as in-region in London."),
    list(state = "Open", text = "Model access in Matresa's AWS account; prompt logging off (week of 5 January)."),
    list(state = "Blocked", text = "Research consent field is False for every account (HC-06): a Matresa decision, ahead of any release."),
    list(state = "Blocked", text = "Live text waits for Matresa's pass marks, DPIA and named readers.")),
  refs = c("francisco2026", "tamen_d1", "tamen_d3", "aws_opus55", "aws_sonnet55", "aws_lhr", "ico_pseudo", "stubbs2015"),
  topics = list(

  # ------------------------------------------------------------------ B1
  list(id = "gB_route", title = "The layered redaction route", short = "Layered route", icon = "\U0001F9F1", fa = "layer-group", phase = "Design",
    summary = "Why redaction is built in layers, what each layer catches, and why the model comes fourth rather than first.",
    learn = list(
      lead = "No single method finds all personal information. Deterministic layers are exact but narrow; a language model is broad but can miss things or change wording. Putting the cheap, exact layers first means the model only has to find what is genuinely contextual, and the final check measures what got through. The route needs the <b>original</b> names to match against, so it runs <b>before or alongside</b> pseudonymisation, never after.",
      cards = list(
        list(icon = "\U0001F5D1", title = "Column removal", body = "Exact and complete for structured identifiers. Catches nothing in free text."),
        list(icon = "\U0001F50E", title = "Known-value matching", body = "Uses the person's own record: their name, nickname, GP, midwife, appointment places. Very high precision for those values."),
        list(icon = "\U0001F523", title = "Pattern rules", body = "Formatted identifiers: emails, UK phone numbers, postcodes, NHS numbers, URLs. Predictable and testable."),
        list(icon = "\U0001F9E0", title = "Claude", body = "Context: 'took Isla to the clinic', 'my partner Dev', 'the café on the high street', a rare diagnosis. Returns typed spans."),
        list(icon = "\u2705", title = "Check", body = "Layers 3 and 4 run again on the output; a person reads a sample at the rate Matresa sets."),
        list(icon = "\U0001F6A7", title = "Hold or release", body = "Failures are held back. Release needs a signed release record.")),
      sections = list(
        list(h = "What replaces each item", html = "<p>Labels keep the text readable: <code>[BABY NAME]</code>, <code>[PARTNER NAME]</code>, <code>[PLACE]</code>, <code>[CLINICIAN]</code>. Dates become gestation week or weeks after birth, so the timeline still works for modelling. Matresa decides the final list.</p>"),
        list(h = "Optional extra layer", html = "<p>OpenAI Privacy Filter, an open-weight model that runs locally, can be compared in testing. It does not cover health conditions or indirect identifiers, so it would supplement Claude, not replace it.</p>")),
      pitfalls = list("Pseudonymising first, which removes the names step 3 needs.", "Asking the model to rewrite the text, which can change meaning and cannot be audited.", "Relying on one layer and reporting its accuracy as the whole route's."),
      takeaways = list("Cheap exact layers first, the model for context, a check last.", "The model lists; code replaces.", "Every step's output is measurable on its own.")),
    diagram = flow("What each layer catches, and in what order",
      lanes = c(txt = "Diary entry", l1 = "Deterministic", l2 = "Model", res = "Result"),
      nodes = list(
        N("t", "Raw sentence", "'Took Isla to Dr Shah at Elm Road, call 07700...'", "data", "txt", 2),
        N("k", "Known-value match", "'Dr Shah' is this user's GP field", "process", "l1", 1),
        N("p", "Pattern rule", "'07700...' matches a UK mobile", "process", "l1", 2),
        N("pc", "Postcode and email rules", "none in this sentence", "process", "l1", 3),
        N("m", "Claude span finder", "'Isla' = baby name; 'Elm Road' = place", "model", "l2", 2),
        N("o", "Redacted sentence", "'Took [BABY NAME] to [CLINICIAN] at [PLACE], call [PHONE]'", "store", "res", 2),
        N("a", "Audit entry", "IDs, span types and counts only", "monitor", "res", 3)),
      edges = list(E("t", "k"), E("t", "p"), E("t", "pc"), E("k", "m", "remaining"), E("p", "m"), E("pc", "m"), E("m", "o", "spans"), E("o", "a", "counts", "event")),
      steps = list(
        S("A real-looking sentence arrives", "It mixes a baby's name, a clinician, a street and a phone number.", c("t"), character(0)),
        S("Known values are matched", "Dr Shah is in this user's GP field, so it is caught exactly, with no guesswork.", c("t", "k"), c("t>k")),
        S("Patterns catch the phone number", "The UK mobile format is caught by a rule; postcode and email rules find nothing here.", c("t", "p", "pc"), c("t>p", "t>pc")),
        S("Claude handles context", "Isla and Elm Road have no fixed format; Claude returns them as a baby name and a place.", c("k", "p", "pc", "m"), c("k>m", "p>m", "pc>m")),
        S("Code writes the redacted text", "Spans are replaced by labels, so the sentence stays readable and nothing else changes.", c("m", "o"), c("m>o")),
        S("Only counts are logged", "The audit records span types and counts per record ID. No text goes into logs.", c("o", "a"), c("o>a")))),
    design_notes = list(
      list(icon = "\U0001F4E5", title = "Typed spans out", body = "Structured output (start, end, type) makes each removal checkable and lets the scoring sheet compare with labels."),
      list(icon = "\U0001F501", title = "Re-run rules on the output", body = "A second pass of layers 3 and 4 catches anything a replacement step mangled."),
      list(icon = "\U0001F4CC", title = "Pin the model ID", body = "Behaviour can change between versions, so the test result belongs to one pinned model ID.")),
    viz = c("mx_layers"),
    quiz = list(
      list(q = "Why does the route need to run before or alongside pseudonymisation?", options = list("Pseudonymisation is slower", "Known-value matching needs the original names, which pseudonymisation removes", "Claude cannot read tokens", "The ICO requires it"), answer = 2, why = "Step 3 matches each person's own names and places; once tokenised they are gone."),
      list(q = "What does the model return?", options = list("A rewritten paragraph", "Typed spans that code then replaces", "A yes/no flag", "A risk score"), answer = 2, why = "Listing spans keeps the text intact and every removal auditable."),
      list(q = "Which layer catches a UK mobile number most reliably?", options = list("Column removal", "Pattern rules", "Claude", "Human sample"), answer = 2, why = "Formatted identifiers are what pattern rules are for."),
      list(q = "Which item most needs the model?", options = list("An email address", "A postcode", "A baby's first name in a sentence", "A phone number column"), answer = 3, why = "Names in free text have no fixed format, so they need context.")),
    exit = list(list(q = "Explain why the model sits fourth in the route, not first.",
      keys = c("Deterministic layers are exact and cheap for what they cover.", "The model then only handles contextual items.", "Errors are easier to attribute and measure layer by layer.", "The final check measures what got through all layers."))),
    refs = c("francisco2026", "neamatullah2008", "stubbs2015", "hhs_deid"),
    reading = list("<b>Stubbs, Kotfila and Uzuner (2015)</b>: results from the i2b2/UTHealth de-identification shared task, showing what automated systems miss.",
                   "<b>HHS de-identification guidance</b>: the Safe Harbor list of 18 identifier types is a useful checklist, used here as a benchmark.")),

  # ------------------------------------------------------------------ B2
  list(id = "gB_region", title = "Model, region and data residency", short = "Model & region", icon = "\U0001F30D", fa = "globe-europe", phase = "Configuration",
    summary = "Which Claude model IDs run in-region in London on Amazon Bedrock, why profiles starting eu. or global. are blocked, and how logging is kept free of text.",
    learn = list(
      lead = "Amazon Bedrock offers three ways to run a model. <b>In-Region</b> keeps requests in the Region you call. <b>Geo</b> routes within a geography such as the EU, which for UK data means leaving the UK. <b>Global</b> routes to any commercial Region. For Matresa only In-Region in <b>eu-west-2 (London)</b> is acceptable. As of 22 December 2026, AWS lists <b>Claude Opus 5.5</b> and <b>Claude Sonnet 5.5</b> with In-Region support in London on the bedrock-runtime endpoint.",
      table_title = "Candidate models (AWS model cards, checked 22 December 2026)",
      table = data.frame(Model = c("<b>Claude Opus 5.5</b>", "<b>Claude Sonnet 5.5</b>", "Claude Sonnet 4.6", "Claude Sonnet 5.6", "Claude Fable 5.2"),
        `Model ID` = c("anthropic.claude-opus-5-5", "anthropic.claude-sonnet-5-5", "anthropic.claude-sonnet-4-6", "\u2013", "\u2013"),
        `London In-Region` = c("Yes", "Yes", "Sources conflict", "No (Global only)", "No (Global only)"),
        Role = c("Test first", "Compare", "Not recommended", "Not usable", "Not usable"), check.names = FALSE),
      cards = list(
        list(icon = "\u2705", title = "Use the bare model ID", body = "Call <code>anthropic.claude-opus-5-5</code> on the bedrock-runtime endpoint in eu-west-2."),
        list(icon = "\u26D4", title = "Block eu. and global.", body = "An IAM policy denies inference profiles whose IDs start <code>eu.</code> or <code>global.</code>, so a mistake cannot route data abroad."),
        list(icon = "\U0001F4DD", title = "No text in logs", body = "CloudWatch model invocation logging stays off. Application logs record record IDs and counts only.")),
      pitfalls = list("Copying an example that uses a global. profile ID.", "Leaving invocation logging on, so the PII being removed is stored in logs.", "Assuming a model in the London console is processed in London."),
      takeaways = list("In-Region, bare model ID, eu-west-2.", "A policy guard, not just a convention.", "Re-check the model card when the model version changes.")),
    diagram = flow("Request path with the residency guard",
      lanes = c(acct = "Matresa AWS account", guard = "Controls", br = "Amazon Bedrock", reg = "Where it runs"),
      nodes = list(
        N("w", "Redaction worker", "runs steps 1 to 7", "process", "acct", 2),
        N("iam", "IAM policy", "deny eu.* and global.* profiles", "guard", "guard", 1),
        N("log", "Logging settings", "invocation logging off", "guard", "guard", 3),
        N("rt", "bedrock-runtime, eu-west-2", "bare model ID", "gateway", "br", 2),
        N("geo", "eu. or global. profile", "blocked", "external", "br", 3),
        N("lon", "London (eu-west-2)", "Opus 5.5 / Sonnet 5.5 In-Region", "model", "reg", 2),
        N("abroad", "Other Regions", "never reached", "external", "reg", 3)),
      edges = list(E("w", "iam", "request", "control"), E("iam", "rt", "allowed"), E("iam", "geo", "denied", "event"), E("rt", "lon"), E("geo", "abroad", "would route", "event"), E("w", "log", "settings", "control")),
      steps = list(
        S("The worker sends a request", "It carries the remaining text for one record and asks for typed spans.", c("w", "iam"), c("w>iam")),
        S("The policy checks the profile", "A bare model ID in eu-west-2 is allowed; anything starting eu. or global. is denied.", c("iam", "rt", "geo"), c("iam>rt", "iam>geo")),
        S("Processing stays in London", "AWS states In-Region requests never leave the Region you call.", c("rt", "lon"), c("rt>lon")),
        S("Abroad is never reached", "Because the profile is denied, the routing path never opens.", c("geo", "abroad"), c("geo>abroad")),
        S("Nothing is logged as text", "Invocation logging is off, so prompts and responses are not stored.", c("w", "log"), c("w>log")))),
    design_notes = list(
      list(icon = "\U0001F4B7", title = "Cost is not the constraint", body = "The text volume is small, so the more capable model is affordable. Missing a name matters more than cost."),
      list(icon = "\U0001F9EA", title = "Compare two models", body = "Opus 5.5 first, Sonnet 5.5 second, on the same test set; the test decides."),
      list(icon = "\U0001F4C6", title = "Lifecycle", body = "Both cards show end of life no sooner than September 2027; plan a re-test before then.")),
    viz = c("mx_residency"),
    quiz = list(
      list(q = "Which Bedrock option keeps UK data in the UK?", options = list("Global cross-Region", "Geo (EU)", "In-Region in eu-west-2", "Any of them"), answer = 3, why = "Only In-Region keeps processing in the Region you call."),
      list(q = "Which model ID would you call?", options = list("global.anthropic.claude-opus-5-5", "eu.anthropic.claude-opus-5-5", "anthropic.claude-opus-5-5", "us.anthropic.claude-opus-5-5"), answer = 3, why = "The bare model ID with In-Region in London."),
      list(q = "Why is Sonnet 4.6 not recommended?", options = list("It is too expensive", "Published sources conflict on whether it can be pinned to London", "It cannot return spans", "It is end of life"), answer = 2, why = "One source lists it in-region but its card gives no in-region endpoint."),
      list(q = "Why switch off CloudWatch invocation logging?", options = list("To save money", "It would store the very text being redacted", "It slows the model", "AWS requires it"), answer = 2, why = "Prompts and responses would contain the personal information.")),
    refs = c("aws_opus55", "aws_sonnet55", "aws_regions", "aws_lhr"),
    reading = list("<b>AWS regional availability page</b>: the definitions of In-Region, Geo and Global, and the table per model.")),

  # ------------------------------------------------------------------ B3
  list(id = "gB_testing", title = "Test design and the gold set", short = "Testing & gold set", icon = "\U0001F4CF", fa = "ruler", phase = "Validation",
    summary = "How to show the route is safe enough: a labelled gold set, recall per text type as the main measure, precision second, and enough labelled identifiers to support the claim.",
    learn = list(
      lead = "A pipeline that runs is not a pipeline that is safe. Safety is shown by comparing the output with a <b>labelled gold set</b>. <b>Recall</b> (the share of personal information caught) is the primary measure, reported separately for diary, transcript, community and AI chat text. <b>Precision</b> (how much was removed that did not need to be) is second, because over-redaction costs research value. The 12-record synthetic set shows the pipeline works; it cannot show it is safe.",
      formulas = list(
        list(name = "Recall (sensitivity)", expr = "recall = TP / (TP + FN)", note = "FN are identifiers the route missed: the dangerous error."),
        list(name = "Precision", expr = "precision = TP / (TP + FP)", note = "FP are words removed that were not personal: the costly error."),
        list(name = "Rule of three", expr = "0 misses in n &rArr; 95% upper bound &asymp; 3 / n", note = "300 labelled identifiers with none missed supports 'fewer than 1% missed' (Hanley and Lippman-Hand, 1983)."),
        list(name = "With k misses", expr = "upper bound = Beta<sub>0.95</sub>(k + 1, n &minus; k)", note = "One-sided exact (Clopper-Pearson) 95% upper limit for the miss rate.")),
      cards = list(
        list(icon = "\U0001F3F7", title = "Two labellers", body = "Two people label the gold set independently and resolve disagreements, so the 'truth' is not one person's opinion."),
        list(icon = "\U0001F9E9", title = "Hard cases on purpose", body = "Babies' and partners' names, rare conditions, places mentioned in passing, misspellings, nicknames."),
        list(icon = "\U0001F4CA", title = "Per text type", body = "A route can be excellent on appointments and weak on transcripts; one pooled number hides that.")),
      pitfalls = list("Reporting one pooled recall number.", "Testing on the same examples used to write the prompt.", "Treating zero misses on 50 identifiers as proof of a low miss rate (the upper bound is still about 6%)."),
      takeaways = list("Recall first, by text type; precision second.", "Size the gold set for the claim you want to make.", "Pass marks are set by Matresa before the test, not after.")),
    diagram = flow("From labelled text to a pass or fail",
      lanes = c(src = "Test material", lab = "Labelling", run = "Run", score = "Score and decide"),
      nodes = list(
        N("syn", "12 synthetic records", "pipeline proof", "data", "src", 1),
        N("tdb", "Fictitious test DB text", "keyboard filler removed", "data", "src", 2),
        N("hard", "Written hard cases", "to reach ~300 identifiers", "data", "src", 3),
        N("l1", "Labeller A", "independent", "actor", "lab", 1),
        N("l2", "Labeller B", "independent", "actor", "lab", 3),
        N("gold", "Agreed gold set", "spans and types", "store", "lab", 2),
        N("pipe", "Route on both models", "pinned model IDs", "process", "run", 2),
        N("sc", "Scoring sheet", "recall and precision per type", "monitor", "score", 1),
        N("pm", "Pass marks (Matresa)", "set before testing", "guard", "score", 2),
        N("dec", "Pass, or fixes listed", "then live sample", "store", "score", 3)),
      edges = list(E("syn", "l1"), E("tdb", "l1"), E("hard", "l2"), E("tdb", "l2"), E("l1", "gold"), E("l2", "gold"), E("gold", "pipe", "unlabelled text"),
                   E("pipe", "sc", "spans"), E("gold", "sc", "labels", "feedback"), E("sc", "pm"), E("pm", "dec")),
      steps = list(
        S("Gather test material", "Synthetic records, cleaned fictitious test text and written hard cases.", c("syn", "tdb", "hard"), character(0)),
        S("Label twice, independently", "Two labellers mark every identifier and its type without seeing each other's work.", c("syn", "tdb", "hard", "l1", "l2"), c("syn>l1", "tdb>l1", "hard>l2", "tdb>l2")),
        S("Agree the gold set", "Disagreements are resolved; the result is the reference truth.", c("l1", "l2", "gold"), c("l1>gold", "l2>gold")),
        S("Run the route on both models", "The unlabelled text goes through Opus 5.5 and Sonnet 5.5 with pinned IDs.", c("gold", "pipe"), c("gold>pipe")),
        S("Score per text type", "Spans are compared with labels: recall and precision for each content type.", c("pipe", "sc", "gold"), c("pipe>sc", "gold>sc")),
        S("Compare with the pass marks", "Matresa's pass marks, set before testing, decide pass or a list of fixes.", c("sc", "pm", "dec"), c("sc>pm", "pm>dec")))),
    design_notes = list(
      list(icon = "\U0001F3AF", title = "Proposed pass marks", body = "No direct identifiers missed in the test sample; at least 95% of indirect identifiers caught, per text type. Matresa decides."),
      list(icon = "\u2696", title = "Precision matters too", body = "Removing every capitalised word would score perfect recall and destroy the research value."),
      list(icon = "\U0001F512", title = "Live sample later", body = "Only after synthetic and test results pass, a small approved live sample is checked by two named readers.")),
    viz = c("mx_recall_n", "mx_threshold"),
    quiz = list(
      list(q = "Which is the primary measure for redaction safety?", options = list("Precision", "Recall", "Accuracy", "Speed"), answer = 2, why = "A missed identifier is the dangerous error, so recall comes first."),
      list(q = "Zero misses in 300 labelled identifiers supports which claim?", options = list("The route never misses", "Fewer than about 1% missed, with 95% confidence (one-sided)", "Fewer than 0.1% missed", "Nothing"), answer = 2, why = "The rule of three gives an upper bound of about 3/300 = 1%."),
      list(q = "Why report recall separately by text type?", options = list("It looks better", "Performance can differ by type and a pooled number hides weak types", "Because the ICO says so", "To reduce the sample size"), answer = 2, why = "Transcripts may behave very differently from appointment titles."),
      list(q = "When are the pass marks set?", options = list("After seeing the results", "Before testing, by Matresa", "By the model", "Never")
           , answer = 2, why = "Setting them first prevents moving the goalposts.")),
    exit = list(list(q = "A colleague says '0 misses on 40 test identifiers, so we are safe'. How do you reply?",
      keys = c("The 95% upper bound with 0/40 is about 3/40, roughly 7.5%.", "That is far above a 1% target.", "About 300 labelled identifiers with none missed are needed for a 1% claim.", "Results should also be split by text type."))),
    refs = c("hanley1983", "stubbs2015", "francisco2026", "neamatullah2008"),
    reading = list("<b>Hanley and Lippman-Hand (1983)</b>: the original 'rule of three' paper for interpreting zero numerators.")),

  # ------------------------------------------------------------------ B4
  list(id = "gB_failclosed", title = "Fail-closed operations and release", short = "Fail closed & release", icon = "\U0001F6A7", fa = "lock", phase = "Operations",
    summary = "How each batch runs: hold anything that fails, times out or cannot be checked, log IDs and counts only, and release only with a signed record.",
    learn = list(
      lead = "In a fail-open system an error lets data through. In a <b>fail-closed</b> system an error stops it. Every record that fails redaction, times out, or cannot be verified goes to a <b>hold queue</b> and never moves downstream on its own. Each batch produces a <b>release record</b>: rules version, model ID, counts, held items and the approver's signature.",
      cards = list(
        list(icon = "\u23F3", title = "Time-outs are failures", body = "A throttled or timed-out model call is not 'no identifiers found'; the record is held and retried."),
        list(icon = "\U0001F4E6", title = "Hold queue", body = "Held records are retried after fixes, or reviewed by a named reader. They are counted in the release record."),
        list(icon = "\u270D", title = "Release record", body = "Source, date, fields, rules version, pinned model ID, counts per type, held count, approver.")),
      sections = list(list(h = "What goes in logs", html = "<p>Record IDs, layer names, span types and counts, durations and error codes. Never the text, never the spans' content.</p>")),
      pitfalls = list("Treating an empty model response as 'clean'.", "Logging the request body in an error handler.", "Releasing a batch while held records are still unexplained."),
      takeaways = list("Errors stop data; they never let it through.", "Logs hold counts, not content.", "No release without a signed record.")),
    diagram = flow("One batch, end to end",
      lanes = c(q = "Queue", w = "Worker", d = "Decision", o = "Outcome"),
      nodes = list(
        N("in", "Batch of records", "from the combined extract", "data", "q", 2),
        N("run", "Redaction worker", "steps 2 to 6 per record", "process", "w", 2),
        N("retry", "Retry with back-off", "throttling and time-outs", "service", "w", 3),
        N("ok", "Checks passed?", "rules re-run; sample read", "guard", "d", 2),
        N("held", "Hold queue", "never released on its own", "guard", "o", 3),
        N("rec", "Release record", "counts, model ID, approver", "monitor", "o", 1),
        N("out", "Redacted batch", "released after signature", "store", "o", 2)),
      edges = list(E("in", "run"), E("run", "retry", "time-out", "event"), E("retry", "run", "retry", "feedback"), E("run", "ok"), E("ok", "out", "yes"), E("ok", "held", "no", "event"),
                   E("out", "rec", "summary"), E("held", "rec", "held count")),
      steps = list(
        S("A batch enters the queue", "Records are processed one by one with their IDs.", c("in", "run"), c("in>run")),
        S("Time-outs are retried, not skipped", "A failed call is retried with back-off; it never counts as 'nothing found'.", c("run", "retry"), c("run>retry", "retry>run")),
        S("Every record is checked", "Rules run again on the output and the sample is read.", c("run", "ok"), c("run>ok")),
        S("Failures are held", "Anything unchecked goes to the hold queue.", c("ok", "held"), c("ok>held")),
        S("Passes wait for signature", "The release record summarises counts and held items; release follows the signature.", c("ok", "out", "rec", "held"), c("ok>out", "out>rec", "held>rec")))),
    design_notes = list(
      list(icon = "\U0001F6D1", title = "Default deny", body = "The pipeline's default outcome for any record is 'held'; release has to be earned."),
      list(icon = "\U0001F9FE", title = "One record per batch", body = "The release record is the audit trail Matresa signs."),
      list(icon = "\U0001F514", title = "Immediate alerts", body = "A missed direct identifier, or data possibly leaving the UK, is reported to the CEO at once.")),
    viz = c("mx_batch"),
    quiz = list(
      list(q = "A model call times out. What happens to the record?", options = list("It is released as clean", "It is retried and, if still failing, held", "It is deleted", "It is sent to another Region"), answer = 2, why = "Time-outs are failures; the record is never released unchecked."),
      list(q = "What may application logs contain?", options = list("The full text", "The spans found", "Record IDs, span types and counts", "The prompt"), answer = 3, why = "Counts and IDs only; never content."),
      list(q = "What must exist before a batch is shared?", options = list("A signed release record", "A Slack message", "A model card", "Nothing")
           , answer = 1, why = "The release record is the gate."),
      list(q = "'Fail closed' means:", options = list("Errors let data through", "Errors stop data moving downstream", "The pipeline shuts down for the night", "Logs are closed"), answer = 2, why = "That is the definition.")),
    checklist = list("Invocation logging off and checked", "App and error logs reviewed for request bodies", "Retry and back-off configured", "Hold queue and owner in place", "Release record template agreed", "Alert route to the CEO agreed"),
    refs = c("francisco2026", "nist_800_188", "ico_dpia"),
    reading = list("<b>NIST SP 800-188</b>: governance for releases of de-identified data, including review boards and documentation.")),

  # ------------------------------------------------------------------ B5 (moved from the former Governance group)
  list(id = "gB_gates", title = "Release gates", short = "Release gates", icon = "\U0001F6AA", fa = "door-closed", phase = "Governance",
    summary = "The sequence of gates between the redaction route and a released extract, and the evidence that closes each one.",
    learn = list(
      lead = "A gate is a condition that must be true, with evidence, before work moves on. The route is <b>confirmed for set-up and testing</b>, but release passes through seven gates. <b>G0, research consent</b>, comes first: D1 found the consent field False for every account, including beta users who consented outside the app (HC-06), so nobody can yet be defined as analysable. Four controller decisions block any live text; the DPIA and a self-harm content route are needed before live text is processed.",
      table_title = "Gates and the evidence that closes them",
      table = data.frame(Gate = c("G0 Research consent field (HC-06)", "G1 Controller decisions", "G2 DPIA and Article 9 condition", "G3 Self-harm content route", "G4 Test pass (synthetic and test DB)", "G5 Approved live sample", "G6 Signed release record"),
        Evidence = c("One dated research-consent field, with wording and version, defining who can be analysed", "Written answers: PI definition, pass marks, deactivated users, raw-text readers", "Completed DPIA naming the Article 9 condition", "Named clinical lead and agreed steps", "Scoring sheet meets pass marks per text type", "Two named readers' check of a small live sample", "Release record with counts, model ID and signature"),
        Owner = c("Matresa governance", "Matresa", "Matresa", "Matresa, clinical lead", "Symran, Blueberry; reviewed by Jose", "Matresa; Symran", "Mari-Carmen"),
        `Proposed by` = c("Before next extract", "16 Jan", "21 Jan", "21 Jan", "16 Jan", "23 Jan", "30 Jan"), check.names = FALSE),
      pitfalls = list("Treating 'route confirmed' as 'release approved'.", "Closing a gate by email without the evidence attached.", "Running the live sample before the DPIA is complete."),
      takeaways = list("Each gate has evidence and an owner.", "Testing on fictitious data continues while decisions are pending.", "Release needs every gate closed.")),
    diagram = flow("Gate sequence to release",
      lanes = c(pre = "Before live text", test = "Testing", live = "Live text", rel = "Release"),
      nodes = list(
        N("g0", "G0 Research consent field", "HC-06: False for every account", "guard", "pre", 0),
        N("g1", "G1 Controller decisions", "PI scope, pass marks, readers, consent", "guard", "pre", 1),
        N("g2", "G2 DPIA and Article 9", "special category data", "guard", "pre", 2),
        N("g3", "G3 Self-harm content route", "named clinical lead", "guard", "pre", 3),
        N("g4", "G4 Test pass", "synthetic and fictitious text", "monitor", "test", 1),
        N("g5", "G5 Approved live sample", "two named readers", "monitor", "live", 2),
        N("g6", "G6 Signed release record", "CEO signature", "guard", "rel", 2),
        N("out", "Redacted extract released", "to D1-D3 and modelling", "store", "rel", 3)),
      edges = list(E("g0", "g1", "who may be analysed"), E("g1", "g4", "pass marks"), E("g1", "g5"), E("g2", "g5"), E("g3", "g5"), E("g4", "g5", "passed"), E("g5", "g6"), E("g6", "out")),
      steps = list(
        S("Consent defines the population", "Until one dated research-consent field exists, no extract can say who may be analysed.", c("g0", "g1"), c("g0>g1")),
        S("Decisions set the bar", "Pass marks must exist before the test, and readers before the live sample.", c("g1", "g4"), c("g1>g4")),
        S("Testing runs on fictitious data", "It can start in mid-January even if decisions are late.", c("g4"), character(0)),
        S("Live text needs three gates closed", "Decisions, the DPIA and the self-harm route all precede the live sample.", c("g1", "g2", "g3", "g5"), c("g1>g5", "g2>g5", "g3>g5")),
        S("The live sample follows a test pass", "Only a route that passed on fictitious data touches live text.", c("g4", "g5"), c("g4>g5")),
        S("Signature releases the extract", "The release record is signed, then the redacted extract is shared.", c("g5", "g6", "out"), c("g5>g6", "g6>out")))),
    viz = c("mx_readiness"),
    quiz = list(
      list(q = "Which gate must close before the test can be judged?", options = list("G6 signature", "G1, because it sets the pass marks", "G5 live sample", "None")
           , answer = 2, why = "The pass marks come from the controller decisions."),
      list(q = "Can testing on fictitious data start before Matresa decides?", options = list("No", "Yes", "Only on live data", "Only after release"), answer = 2, why = "Fictitious testing continues; only live text waits."),
      list(q = "What must be in place before any live text is processed?", options = list("Only the test pass", "Decisions, the DPIA and the self-harm route", "Only the signature", "A press release"), answer = 2, why = "G1-G3 precede G5."),
      list(q = "What closes G6?", options = list("A verbal OK", "A signed release record", "The weekly note", "A passing quiz")
           , answer = 2, why = "Signature on the release record.")),
    checklist = list("G0 Research consent recorded in one dated field (HC-06)", "G1 Controller decisions in writing", "G2 DPIA complete with Article 9 condition", "G3 Self-harm content route with named clinical lead", "G4 Test pass per text type", "G5 Approved live sample checked", "G6 Release record signed"),
    refs = c("ico_dpia", "ico_special", "francisco2026", "tamen_d1", "nice_cg192"),
    reading = list("<b>ICO, Special category data</b>: why health data needs an Article 9 condition as well as a lawful basis."))
  )
)
