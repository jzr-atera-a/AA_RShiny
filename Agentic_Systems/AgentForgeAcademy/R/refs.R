# R/refs.R — every source the app cites, written in Harvard style, keyed for reuse.
# Book entries name the edition and publisher; papers name the venue; web pages carry an access date.

ACC <- "(Accessed: 26 December 2026)"
REFS <- list(
  # Core books of the study plan
  huyen2022   = "Huyen, C. (2022) <i>Designing machine learning systems: an iterative process for production-ready applications</i>. Sebastopol, CA: O'Reilly Media.",
  huyen2025   = "Huyen, C. (2025) <i>AI engineering: building applications with foundation models</i>. Sebastopol, CA: O'Reilly Media.",
  albada2025  = "Albada, M. (2025) <i>Building applications with AI agents: designing and implementing multiagent systems</i>. Sebastopol, CA: O'Reilly Media.",
  koenig2026  = "Koenigstein, N. (2026) <i>AI agents: the definitive guide</i>. Sebastopol, CA: O'Reilly Media.",
  stratis2026 = "Stratis, K. (2026) <i>AI agents with MCP</i>. Sebastopol, CA: O'Reilly Media.",
  groot2026   = "Grootendorst, M. and Alammar, J. (2026) <i>An illustrated guide to AI agents</i>. Early release. Sebastopol, CA: O'Reilly Media.",
  # Foundations
  vaswani2017 = "Vaswani, A., Shazeer, N., Parmar, N., Uszkoreit, J., Jones, L., Gomez, A.N., Kaiser, \u0141. and Polosukhin, I. (2017) 'Attention is all you need', <i>Advances in Neural Information Processing Systems</i>, 30, pp. 5998\u20136008.",
  sennrich2016 = "Sennrich, R., Haddow, B. and Birch, A. (2016) 'Neural machine translation of rare words with subword units', in <i>Proceedings of the 54th Annual Meeting of the Association for Computational Linguistics</i>. Berlin: ACL, pp. 1715\u20131725.",
  holtzman2020 = "Holtzman, A., Buys, J., Du, L., Forbes, M. and Choi, Y. (2020) 'The curious case of neural text degeneration', in <i>International Conference on Learning Representations (ICLR)</i>.",
  wei2022     = "Wei, J., Wang, X., Schuurmans, D., Bosma, M., Ichter, B., Xia, F., Chi, E., Le, Q. and Zhou, D. (2022) 'Chain-of-thought prompting elicits reasoning in large language models', <i>Advances in Neural Information Processing Systems</i>, 35, pp. 24824\u201324837.",
  snell2024   = "Snell, C., Lee, J., Xu, K. and Kumar, A. (2024) 'Scaling LLM test-time compute optimally can be more effective than scaling model parameters', <i>arXiv preprint</i> arXiv:2408.03314.",
  ouyang2022  = "Ouyang, L., Wu, J., Jiang, X., Almeida, D., Wainwright, C.L., Mishkin, P. et al. (2022) 'Training language models to follow instructions with human feedback', <i>Advances in Neural Information Processing Systems</i>, 35, pp. 27730\u201327744.",
  deepseek2025 = "DeepSeek-AI (2025) 'DeepSeek-R1: incentivizing reasoning capability in LLMs via reinforcement learning', <i>arXiv preprint</i> arXiv:2501.12948.",
  karpathy_nanogpt = paste("Karpathy, A. (2023) <i>nanoGPT</i> [Source code]. GitHub. Available at: https://github.com/karpathy/nanoGPT", ACC),
  # Agents
  anthropic2024 = paste("Anthropic (2024) <i>Building effective agents</i>. 19 December. Available at: https://www.anthropic.com/engineering/building-effective-agents", ACC),
  yao2023react = "Yao, S., Zhao, J., Yu, D., Du, N., Shafran, I., Narasimhan, K. and Cao, Y. (2023) 'ReAct: synergizing reasoning and acting in language models', in <i>International Conference on Learning Representations (ICLR)</i>.",
  shinn2023   = "Shinn, N., Cassano, F., Gopinath, A., Narasimhan, K. and Yao, S. (2023) 'Reflexion: language agents with verbal reinforcement learning', <i>Advances in Neural Information Processing Systems</i>, 36.",
  yao2023tot  = "Yao, S., Yu, D., Zhao, J., Shafran, I., Griffiths, T.L., Cao, Y. and Narasimhan, K. (2023) 'Tree of thoughts: deliberate problem solving with large language models', <i>Advances in Neural Information Processing Systems</i>, 36.",
  wu2023autogen = "Wu, Q., Bansal, G., Zhang, J., Wu, Y., Li, B., Zhu, E. et al. (2023) 'AutoGen: enabling next-gen LLM applications via multi-agent conversation', <i>arXiv preprint</i> arXiv:2308.08155.",
  park2023    = "Park, J.S., O'Brien, J.C., Cai, C.J., Morris, M.R., Liang, P. and Bernstein, M.S. (2023) 'Generative agents: interactive simulacra of human behavior', in <i>Proceedings of the 36th Annual ACM Symposium on User Interface Software and Technology (UIST)</i>. New York: ACM.",
  langgraph_docs = paste("LangChain (2026) <i>LangGraph documentation</i>. Available at: https://langchain-ai.github.io/langgraph/", ACC),
  # Tools, MCP, memory
  mcp2026     = paste("Model Context Protocol (2026) <i>Specification, version 2026-07-28: changelog</i>. Available at: https://modelcontextprotocol.io/specification/2026-07-28/changelog", ACC),
  ms_mcp_guide = paste("Microsoft (2026) <i>MCP Azure security guide: what's new</i>. Available at: https://microsoft.github.io/mcp-azure-security-guide/whats-new/", ACC),
  google2025a2a = paste("Google (2025) <i>Announcing the Agent2Agent protocol (A2A)</i>. 9 April. Available at: https://developers.googleblog.com/en/a2a-a-new-era-of-agent-interoperability/", ACC),
  schick2023  = "Schick, T., Dwivedi-Yu, J., Dess\u00EC, R., Raileanu, R., Lomeli, M., Zettlemoyer, L., Cancedda, N. and Scialom, T. (2023) 'Toolformer: language models can teach themselves to use tools', <i>Advances in Neural Information Processing Systems</i>, 36.",
  lewis2020   = "Lewis, P., Perez, E., Piktus, A., Petroni, F., Karpukhin, V., Goyal, N. et al. (2020) 'Retrieval-augmented generation for knowledge-intensive NLP tasks', <i>Advances in Neural Information Processing Systems</i>, 33, pp. 9459\u20139474.",
  liu2024lost = "Liu, N.F., Lin, K., Hewitt, J., Paranjape, A., Bevilacqua, M., Petroni, F. and Liang, P. (2024) 'Lost in the middle: how language models use long contexts', <i>Transactions of the Association for Computational Linguistics</i>, 12, pp. 157\u2013173.",
  packer2023  = "Packer, C., Wooders, S., Lin, K., Fang, V., Patil, S.G., Stoica, I. and Gonzalez, J.E. (2023) 'MemGPT: towards LLMs as operating systems', <i>arXiv preprint</i> arXiv:2310.08560.",
  robertson2009 = "Robertson, S. and Zaragoza, H. (2009) 'The probabilistic relevance framework: BM25 and beyond', <i>Foundations and Trends in Information Retrieval</i>, 3(4), pp. 333\u2013389.",
  cormack2009 = "Cormack, G.V., Clarke, C.L.A. and B\u00FCttcher, S. (2009) 'Reciprocal rank fusion outperforms Condorcet and individual rank learning methods', in <i>Proceedings of the 32nd International ACM SIGIR Conference</i>. New York: ACM, pp. 758\u2013759.",
  # Building models
  hu2022lora  = "Hu, E.J., Shen, Y., Wallis, P., Allen-Zhu, Z., Li, Y., Wang, S., Wang, L. and Chen, W. (2022) 'LoRA: low-rank adaptation of large language models', in <i>International Conference on Learning Representations (ICLR)</i>.",
  dettmers2023 = "Dettmers, T., Pagnoni, A., Holtzman, A. and Zettlemoyer, L. (2023) 'QLoRA: efficient finetuning of quantized LLMs', <i>Advances in Neural Information Processing Systems</i>, 36.",
  rafailov2023 = "Rafailov, R., Sharma, A., Mitchell, E., Ermon, S., Manning, C.D. and Finn, C. (2023) 'Direct preference optimization: your language model is secretly a reward model', <i>Advances in Neural Information Processing Systems</i>, 36.",
  schulman2017 = "Schulman, J., Wolski, F., Dhariwal, P., Radford, A. and Klimov, O. (2017) 'Proximal policy optimization algorithms', <i>arXiv preprint</i> arXiv:1707.06347.",
  shao2024    = "Shao, Z., Wang, P., Zhu, Q., Xu, R., Song, J., Bi, X. et al. (2024) 'DeepSeekMath: pushing the limits of mathematical reasoning in open language models', <i>arXiv preprint</i> arXiv:2402.03300.",
  hinton2015  = "Hinton, G., Vinyals, O. and Dean, J. (2015) 'Distilling the knowledge in a neural network', <i>arXiv preprint</i> arXiv:1503.02531.",
  frantar2023 = "Frantar, E., Ashkboos, S., Hoefler, T. and Alistarh, D. (2023) 'GPTQ: accurate post-training quantization for generative pre-trained transformers', in <i>International Conference on Learning Representations (ICLR)</i>.",
  kwon2023    = "Kwon, W., Li, Z., Zhuang, S., Sheng, Y., Zheng, L., Yu, C.H., Gonzalez, J.E., Zhang, H. and Stoica, I. (2023) 'Efficient memory management for large language model serving with PagedAttention', in <i>Proceedings of the 29th Symposium on Operating Systems Principles (SOSP)</i>. New York: ACM, pp. 611\u2013626.",
  leviathan2023 = "Leviathan, Y., Kalman, M. and Matias, Y. (2023) 'Fast inference from transformers via speculative decoding', in <i>Proceedings of the 40th International Conference on Machine Learning (ICML)</i>. PMLR 202, pp. 19274\u201319286.",
  trl_docs    = paste("Hugging Face (2026) <i>TRL: transformer reinforcement learning, documentation</i>. Available at: https://huggingface.co/docs/trl", ACC),
  unsloth_grpo = paste("Unsloth (2026) <i>Tutorial: train your own reasoning model with GRPO</i>. Available at: https://unsloth.ai/docs/get-started/reinforcement-learning-rl-guide/tutorial-train-your-own-reasoning-model-with-grpo", ACC),
  hf_course   = paste("Hugging Face (2026) <i>LLM course, chapter 12: practical exercise, GRPO with Unsloth</i>. Available at: https://huggingface.co/learn/llm-course/en/chapter12/6", ACC),
  # Evaluation
  chen2021    = "Chen, M., Tworek, J., Jun, H., Yuan, Q., Pinto, H.P.d.O., Kaplan, J. et al. (2021) 'Evaluating large language models trained on code', <i>arXiv preprint</i> arXiv:2107.03374.",
  zheng2023   = "Zheng, L., Chiang, W.-L., Sheng, Y., Zhuang, S., Wu, Z., Zhuang, Y. et al. (2023) 'Judging LLM-as-a-judge with MT-Bench and Chatbot Arena', <i>Advances in Neural Information Processing Systems</i>, 36.",
  jimenez2024 = "Jimenez, C.E., Yang, J., Wettig, A., Yao, S., Pei, K., Press, O. and Narasimhan, K. (2024) 'SWE-bench: can language models resolve real-world GitHub issues?', in <i>International Conference on Learning Representations (ICLR)</i>.",
  barres2025  = "Barres, V., Dong, H., Ray, S., Si, X. and Narasimhan, K. (2025) '\u03C4\u00B2-bench: evaluating conversational agents in a dual-control environment', <i>arXiv preprint</i> arXiv:2506.07982.",
  merrill2026 = "Merrill, M.A. et al. (2026) 'Terminal-Bench 2.0', <i>arXiv preprint</i> arXiv:2601.11868.",
  yehudai2026 = "Yehudai, A., Eden, L., Li, A., Uziel, G. et al. (2026) 'A survey on evaluation of LLM-based agents', in <i>Findings of the Association for Computational Linguistics: ACL 2026</i>, pp. 26690\u201326714.",
  cohen1960   = "Cohen, J. (1960) 'A coefficient of agreement for nominal scales', <i>Educational and Psychological Measurement</i>, 20(1), pp. 37\u201346.",
  wilson1927  = "Wilson, E.B. (1927) 'Probable inference, the law of succession, and statistical inference', <i>Journal of the American Statistical Association</i>, 22(158), pp. 209\u2013212.",
  kohavi2020  = "Kohavi, R., Tang, D. and Xu, Y. (2020) <i>Trustworthy online controlled experiments: a practical guide to A/B testing</i>. Cambridge: Cambridge University Press.",
  otel_docs   = paste("OpenTelemetry (2026) <i>Semantic conventions for generative AI systems</i>. Available at: https://opentelemetry.io/docs/specs/semconv/gen-ai/", ACC),
  # Production and security
  beyer2016   = "Beyer, B., Jones, C., Petoff, J. and Murphy, N.R. (eds.) (2016) <i>Site reliability engineering: how Google runs production systems</i>. Sebastopol, CA: O'Reilly Media.",
  nygard2018  = "Nygard, M.T. (2018) <i>Release it! Design and deploy production-ready software</i>. 2nd edn. Raleigh, NC: Pragmatic Bookshelf.",
  shostack2014 = "Shostack, A. (2014) <i>Threat modeling: designing for security</i>. Indianapolis, IN: Wiley.",
  greshake2023 = "Greshake, K., Abdelnabi, S., Mishra, S., Endres, C., Holz, T. and Fritz, M. (2023) 'Not what you've signed up for: compromising real-world LLM-integrated applications with indirect prompt injection', in <i>Proceedings of the 16th ACM Workshop on Artificial Intelligence and Security (AISec)</i>. New York: ACM, pp. 79\u201390.",
  owasp2025   = paste("OWASP Foundation (2025) <i>OWASP top 10 for large language model applications 2025</i>. Available at: https://genai.owasp.org/llm-top-10/", ACC),
  willison2025 = paste("Willison, S. (2025) <i>The lethal trifecta for AI agents: private data, untrusted content, and external communication</i>. 16 June. Available at: https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/", ACC),
  euaiact2024 = "European Union (2024) 'Regulation (EU) 2024/1689 of the European Parliament and of the Council laying down harmonised rules on artificial intelligence (Artificial Intelligence Act)', <i>Official Journal of the European Union</i>, L series, 12 July.",
  nist2023    = "National Institute of Standards and Technology (2023) <i>Artificial intelligence risk management framework (AI RMF 1.0)</i>. NIST AI 100-1. Gaithersburg, MD: NIST.",
  # Capstone and career
  splunk2026  = paste("Wells, J. (2026) <i>Top agent frameworks to use in 2026: a comparison</i>. Splunk. Available at: https://www.splunk.com/en_us/blog/learn/agent-frameworks.html", ACC),
  langchain2026 = paste("LangChain (2026) <i>The best AI agent frameworks in 2026</i>. Available at: https://www.langchain.com/resources/ai-agent-frameworks", ACC),
  anthropic_api = paste("Anthropic (2026) <i>Claude API documentation: messages</i>. Available at: https://docs.claude.com/en/api/messages", ACC),
  bigquery_docs = paste("Google Cloud (2026) <i>BigQuery documentation</i>. Available at: https://cloud.google.com/bigquery/docs", ACC)
)

ref_html <- function(key) REFS[[key]] %||% paste0("[missing reference: ", key, "]")
ref_sort_key <- function(key) tolower(gsub("<[^>]+>", "", ref_html(key)))

# The Harvard reference box shown in every group introduction and every Read & Cite tab
refs_box <- function(keys, id, title = "References (Harvard style)") {
  keys <- unique(keys[keys %in% names(REFS)])
  keys <- keys[order(vapply(keys, ref_sort_key, ""))]
  tags$div(class = "af-refs",
    tags$div(class = "af-refs-h", tags$span(title), copy_btn(id, "Copy all")),
    tags$ol(id = id, class = "af-refs-list", lapply(keys, function(k) tags$li(HTML(ref_html(k))))),
    tags$div(class = "af-refs-note", sprintf("%d sources. Web pages give the date they were checked; preprints are cited as arXiv preprints.", length(keys))))
}

# In-text citation, Harvard style: (Author, Year)
cite <- function(key) {
  txt <- gsub("<[^>]+>", "", ref_html(key))
  au <- sub("^([^(]+)\\(.*$", "\\1", txt); yr <- sub("^[^(]*\\(([0-9]{4}[a-z]?)\\).*$", "\\1", txt)
  au <- trimws(sub(",\\s*$", "", au)); surnames <- regmatches(au, gregexpr("[A-Z][A-Za-z\u00C0-\u017F'\\-]+(?=, [A-Z]\\.)", au, perl = TRUE))[[1]]
  who <- if (length(surnames) == 0) sub(" \\(.*$", "", au) else if (length(surnames) == 1) surnames else if (length(surnames) == 2) paste(surnames, collapse = " and ") else paste(surnames[1], "et al.")
  sprintf("(%s, %s)", who, yr)
}
