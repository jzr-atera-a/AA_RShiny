# R/mx_refs.R
# ===============================================================================
# Harvard-style references for the v2 content groups. Every published entry is
# a real, independently verifiable source. Entries marked "Internal document"
# are Matresa project papers: they ground facts about this project, not claims
# about the wider evidence. The v1 REFERENCES list (R/utils_ppd_risk.R) is
# merged in, so a key from either list can be cited.
# ===============================================================================

MX_ACC <- "(Accessed: 27 December 2026)."
mx_u <- function(t, url) paste0(t, " Available at: <a href='", url, "' target='_blank'>", url, "</a> ", MX_ACC)

MX_REFS <- list(
  # ---- project documents (internal)
  tamen2026 = "Tamen, C. (2026) <i>Matresa mid-point check-in: choosing the prediction use case</i>. Internal document, health data science consultancy, 22 October.",
  tamen_d1 = "Tamen, C. (2026a) <i>Matresa Deliverable 1: data collection and structure - what the extract shows</i>. Final v1, November 2026. Internal document, health data science consultancy.",
  tamen_wb = "Tamen, C. (2026b) <i>Matresa Deliverable 1 working workbook</i>. Version 1.1, 20 November 2026 (Issues tab: 23 issues). Internal document.",
  tamen_d2 = "Tamen, C. (2026c) <i>Matresa Deliverable 2: research data gaps</i>. Final v1. Internal document, health data science consultancy.",
  tamen_d3 = "Tamen, C. (2026d) <i>Matresa Deliverable 3: perinatal mental health - prediction feasibility brief</i>. Final v1. Internal document, health data science consultancy.",
  tamen_d4 = "Tamen, C. (2026e) <i>Matresa Deliverable 4: external research routes</i>. Final. Internal document, health data science consultancy.",
  tamen_code = "Tamen, C. (2026f) <i>Matresa app extract: data profiling code (Deliverable 1)</i>. Version 1.0, November 2026. Python notebooks and modules; internal.",
  agne2026 = "Agne, Dr (2026) <i>Matresa: predictive modelling for perinatal mental health \u2013 multimodal data framework</i>. Internal document, University of Warwick.",
  francisco2026 = "Francisco, J. (2026) <i>Matresa free-text PII redaction: feedback, objectives and route plan from January 2027</i>. Internal advisory paper, 22 December.",
  matresa_schema = "Matresa (2026) <i>Matresa database schema and data dictionary, version 3</i>. Internal documents.",
  matresa_extract = "Matresa (2026) <i>Test database extract: structural review of 9 December 2026</i>. Internal review using counts and field names only.",
  # ---- cloud and regulation
  aws_opus55 = mx_u("Amazon Web Services (2026) <i>Claude Opus 5.5: Amazon Bedrock model card</i>.", "https://docs.aws.amazon.com/bedrock/latest/userguide/model-card-anthropic-claude-opus-5-5.html"),
  aws_sonnet55 = mx_u("Amazon Web Services (2026) <i>Claude Sonnet 5.5: Amazon Bedrock model card</i>.", "https://docs.aws.amazon.com/bedrock/latest/userguide/model-card-anthropic-claude-sonnet-5-5.html"),
  aws_regions = mx_u("Amazon Web Services (2026) <i>Regional availability by models: Amazon Bedrock user guide</i>.", "https://docs.aws.amazon.com/bedrock/latest/userguide/models-region-compatibility.html"),
  aws_lhr = mx_u("Amazon Web Services (2026) <i>Amazon Bedrock expands Claude models in-region support in the UK (London)</i>. What's New, 30 September.", "https://aws.amazon.com/about-aws/whats-new/2026/09/claude-region-expansion-lhr/"),
  ico_pseudo = mx_u("Information Commissioner's Office (2025) <i>Pseudonymisation</i>. UK GDPR guidance and resources: anonymisation.", "https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/data-sharing/anonymisation/pseudonymisation/"),
  ico_research = mx_u("Information Commissioner's Office (2024) <i>What are the appropriate safeguards?</i> UK GDPR guidance: the research provisions.", "https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/the-research-provisions/what-are-the-appropriate-safeguards/"),
  ico_dpia = mx_u("Information Commissioner's Office (2023) <i>Data protection impact assessments (DPIAs)</i>. UK GDPR guidance: accountability and governance.", "https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/accountability-and-governance/data-protection-impact-assessments-dpias/"),
  ico_special = mx_u("Information Commissioner's Office (2023) <i>Special category data</i>. UK GDPR guidance: lawful basis.", "https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/lawful-basis/special-category-data/"),
  hhs_deid = mx_u("US Department of Health and Human Services (2012) <i>Guidance regarding methods for de-identification of protected health information in accordance with the HIPAA Privacy Rule</i>.", "https://www.hhs.gov/hipaa/for-professionals/special-topics/de-identification/index.html"),
  nist_800_188 = mx_u("Garfinkel, S., Near, J., Dajani, A., Singer, P. and Guttman, B. (2023) <i>De-identifying government datasets: techniques and governance</i>. NIST Special Publication 800-188. Gaithersburg, MD: National Institute of Standards and Technology.", "https://csrc.nist.gov/pubs/sp/800/188/final"),
  mhra_samd = mx_u("Medicines and Healthcare products Regulatory Agency (2023) <i>Software and artificial intelligence (AI) as a medical device</i>. GOV.UK guidance.", "https://www.gov.uk/government/publications/software-and-artificial-intelligence-ai-as-a-medical-device"),
  nice_cg192 = mx_u("National Institute for Health and Care Excellence (2014) <i>Antenatal and postnatal mental health: clinical management and service guidance</i>. Clinical guideline CG192 (last updated 2020).", "https://www.nice.org.uk/guidance/cg192"),
  # ---- de-identification research
  neamatullah2008 = "Neamatullah, I., Douglass, M.M., Lehman, L.H., Reisner, A., Villarroel, M., Long, W.J., Szolovits, P., Moody, G.B., Mark, R.G. and Clifford, G.D. (2008) 'Automated de-identification of free-text medical records', <i>BMC Medical Informatics and Decision Making</i>, 8, 32.",
  stubbs2015 = "Stubbs, A., Kotfila, C. and Uzuner, \u00D6. (2015) 'Automated systems for the de-identification of longitudinal clinical narratives: overview of 2014 i2b2/UTHealth shared task Track 1', <i>Journal of Biomedical Informatics</i>, 58(Suppl.), pp. S11\u2013S19.",
  hanley1983 = "Hanley, J.A. and Lippman-Hand, A. (1983) 'If nothing goes wrong, is everything all right? Interpreting zero numerators', <i>JAMA</i>, 249(13), pp. 1743\u20131745.",
  # ---- measurement
  kroenke2001 = "Kroenke, K., Spitzer, R.L. and Williams, J.B.W. (2001) 'The PHQ-9: validity of a brief depression severity measure', <i>Journal of General Internal Medicine</i>, 16(9), pp. 606\u2013613.",
  spitzer2006 = "Spitzer, R.L., Kroenke, K., Williams, J.B.W. and L\u00F6we, B. (2006) 'A brief measure for assessing generalized anxiety disorder: the GAD-7', <i>Archives of Internal Medicine</i>, 166(10), pp. 1092\u20131097.",
  levis2020 = "Levis, B., Negeri, Z., Sun, Y., Benedetti, A. and Thombs, B.D. (2020) 'Accuracy of the Edinburgh Postnatal Depression Scale (EPDS) for screening to detect major depression among pregnant and postpartum women: systematic review and meta-analysis of individual participant data', <i>BMJ</i>, 371, m4022.",
  # ---- perinatal mental health evidence
  howard2020 = "Howard, L.M. and Khalifeh, H. (2020) 'Perinatal mental health: a review of progress and challenges', <i>World Psychiatry</i>, 19(3), pp. 313\u2013327.",
  woody2017 = "Woody, C.A., Ferrari, A.J., Siskind, D.J., Whiteford, H.A. and Harris, M.G. (2017) 'A systematic review and meta-regression of the prevalence and incidence of perinatal depression', <i>Journal of Affective Disorders</i>, 219, pp. 86\u201392.",
  biaggi2016 = "Biaggi, A., Conroy, S., Pawlby, S. and Pariante, C.M. (2016) 'Identifying the women at risk of antenatal anxiety and depression: a systematic review', <i>Journal of Affective Disorders</i>, 191, pp. 62\u201377.",
  oconnor2019 = "O'Connor, E., Senger, C.A., Henninger, M.L., Coppola, E. and Gaynes, B.N. (2019) 'Interventions to prevent perinatal depression: evidence report and systematic review for the US Preventive Services Task Force', <i>JAMA</i>, 321(6), pp. 588\u2013601.",
  # ---- passive sensing
  saeb2015 = "Saeb, S., Zhang, M., Karr, C.J., Schueller, S.M., Corden, M.E., Kording, K.P. and Mohr, D.C. (2015) 'Mobile phone sensor correlates of depressive symptom severity in daily-life behavior: an exploratory study', <i>Journal of Medical Internet Research</i>, 17(7), e175.",
  kemp2010 = "Kemp, A.H., Quintana, D.S., Gray, M.A., Felmingham, K.L., Brown, K. and Gatt, J.M. (2010) 'Impact of depression and antidepressant treatment on heart rate variability: a review and meta-analysis', <i>Biological Psychiatry</i>, 67(11), pp. 1067\u20131074.",
  cummins2015 = "Cummins, N., Scherer, S., Krajewski, J., Schnieder, S., Epps, J. and Quatieri, T.F. (2015) 'A review of depression and suicide risk assessment using speech analysis', <i>Speech Communication</i>, 71, pp. 10\u201349.",
  # ---- prediction modelling methods
  collins2016 = "Collins, G.S., Ogundimu, E.O. and Altman, D.G. (2016) 'Sample size considerations for the external validation of a multivariable prognostic model: a resampling study', <i>Statistics in Medicine</i>, 35(2), pp. 214\u2013226.",
  riley2020 = "Riley, R.D., Ensor, J., Snell, K.I.E., Harrell, F.E., Martin, G.P., Reitsma, J.B., Moons, K.G.M., Collins, G. and van Smeden, M. (2020) 'Calculating the sample size required for developing a clinical prediction model', <i>BMJ</i>, 368, m441.",
  collins2024 = "Collins, G.S., Moons, K.G.M., Dhiman, P., Riley, R.D., Beam, A.L., Van Calster, B. et al. (2024) 'TRIPOD+AI statement: updated guidance for reporting clinical prediction models that use regression or machine learning methods', <i>BMJ</i>, 385, e078378.",
  moons2025 = "Moons, K.G.M., Damen, J.A.A., Kaul, T., Hooft, L., Andaur Navarro, C., Dhiman, P. et al. (2025) 'PROBAST+AI: an updated quality, risk of bias, and applicability assessment tool for prediction models using regression or artificial intelligence methods', <i>BMJ</i>, 388, e082505.",
  vancalster2019 = "Van Calster, B., McLernon, D.J., van Smeden, M., Wynants, L. and Steyerberg, E.W. (2019) 'Calibration: the Achilles heel of predictive analytics', <i>BMC Medicine</i>, 17, 230.",
  steyerberg2019 = "Steyerberg, E.W. (2019) <i>Clinical prediction models: a practical approach to development, validation, and updating</i>. 2nd edn. Cham: Springer.",
  kaufman2012 = "Kaufman, S., Rosset, S., Perlich, C. and Stitelman, O. (2012) 'Leakage in data mining: formulation, detection, and avoidance', <i>ACM Transactions on Knowledge Discovery from Data</i>, 6(4), article 15."
)

# v1 references stay citable by their original keys
mx_ref_text <- function(key) {
  if (!is.null(MX_REFS[[key]])) return(MX_REFS[[key]])
  if (exists("REFERENCES") && !is.null(REFERENCES[[key]])) return(mx_esc(REFERENCES[[key]]$text))
  NA_character_
}

# Harvard reference list with a copy button
mx_refs_box <- function(keys, id, title = "References (Harvard style)") {
  keys <- unique(keys)
  txt <- vapply(keys, mx_ref_text, "")
  ord <- order(gsub("<[^>]+>", "", txt))
  tags$div(class = "mx-refs",
    tags$div(class = "mx-refs-h", tags$span(title),
      tags$button(class = "btn mx-btn-ghost mx-copy", `data-target` = id, type = "button", "Copy list")),
    tags$ol(id = id, lapply(txt[ord], function(t) tags$li(HTML(t)))))
}
