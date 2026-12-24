# modules/Strategic Analysis/diagram_tool_guide.R
# ---- module --------------------------------------------------------------------------------------
# id:           diagram_tool_guide
# name:         Diagram Tool Guide
# label:        Tool Guide
# icon:         book-open
# description:  Reference guide to all Strategic Analysis diagram types - what each is for and when to ask the Editing Tool for it
# packages:     shiny, shinydashboard
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

# Small local helper - not exported, just keeps the 32 cards below
# consistent. Adds a "Learn more" link to a verified, reputable external
# source for each framework, with a one-line note on what that page covers.
.strategy_tool_card <- function(name, when_to_use, shape_note, sample_request, learn_url, learn_note) {
  box(
    title = name, status = "primary", solidHeader = TRUE, width = 6,
    p(tags$strong("Use it when: "), when_to_use),
    p(tags$strong("How it's drawn: "), shape_note),
    div(class = "example-box",
        h4("Try asking for it like this:"),
        p(tags$em(sample_request))
    ),
    p(style = "margin-top: 10px; font-size: 0.9em;",
      tags$i(class = "fa fa-external-link-alt"), " ",
      tags$a(href = learn_url, target = "_blank", rel = "noopener noreferrer", "Learn more"),
      " - ", learn_note)
  )
}

.strategy_group_header <- function(group_label, group_description) {
  fluidRow(
    box(width = 12, status = "warning", solidHeader = FALSE,
        style = "background-color: #FFFACD; border-left: 5px solid #FF8C00;",
        h4(group_label, style = "margin-top: 0;"),
        p(group_description, style = "margin-bottom: 0;")
    )
  )
}

diagram_tool_guide_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(title = "Which strategy framework should I ask for?", status = "primary", solidHeader = TRUE, width = 12,
          p("Each entry below is one value of the ", tags$strong("Framework"), " dropdown on the Generate ",
            "Diagram tab, organized by which ", tags$strong("Diagram Group"), " (strategic lens) it belongs ",
            "to. Pick the Group first, then the specific Framework. The Editing Tool fills in the content, but the ",
            "framework's exact structure - its named quadrants, axes, cells, or stages - is fixed by this ",
            "choice, not left to the Editing Tool to guess. Each card also links to a reputable external source if you ",
            "want to read more about the framework itself before using it.")
      )
    ),

    .strategy_group_header("RULES & GUIDELINES", "Turning a concept or situation into a short set of rules you can follow."),
    fluidRow(
      .strategy_tool_card(
        "Rules Table (rule / rationale / example)",
        "you want a clear, numbered set of rules for a concept or situation - a first date, a difficult conversation, running a startup team - each with why it works, a book or online reference, and a practical example. In Generate Diagram you can set the number of rules, the outcome you want and a book or resource to follow.",
        "a three-column table: Rule, Rationale and Reference, Practical Example - one numbered row per rule.",
        "\"Give me 6 rules for a successful salary negotiation, based on Never Split the Difference\"",
        "https://www.pon.harvard.edu/daily/negotiation-skills-daily/principled-negotiation",
        "An example of a rule-based approach: Harvard's Program on Negotiation on the principles of Getting to Yes."
      ),
      box(title = "Moving to Situational Analysis", status = "info", solidHeader = TRUE, width = 6,
          p("Rules tell you how to act. The Situational Analysis frameworks below help you understand the situation ",
            "before deciding anything.")
      )
    ),

    .strategy_group_header("SITUATIONAL ANALYSIS", "Understanding the current internal and external situation before deciding anything."),
    fluidRow(
      .strategy_tool_card(
        "SWOT Analysis",
        "you need a broad first-pass assessment of internal strengths/weaknesses and external opportunities/threats.",
        "a true 2x2 grid (Strengths, Weaknesses, Opportunities, Threats).",
        "\"Build a SWOT for whether we should enter the Brazilian market\"",
        "https://www.mindtools.com/your-toolkit/strategy-analysis/swot/",
        "MindTools' full walkthrough with a worked example and downloadable template."
      ),
      .strategy_tool_card(
        "PESTEL Analysis",
        "you need to scan the macro-environment across political, economic, social, technological, environmental, and legal factors.",
        "a 2-row x 3-column grid, in that fixed order.",
        "\"Run a PESTEL analysis on expanding our fintech product into the EU\"",
        "https://www.mindtools.com/aqa3q37/pest-analysis/",
        "MindTools' guide (covers the PEST/PESTEL/PESTLE family of variants and their origin)."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Porter's Five Forces",
        "you need to assess the competitive intensity and attractiveness of an industry.",
        "a hub-and-spoke network - the industry is the hub, the five forces are the spokes.",
        "\"Build a Five Forces analysis of the airline industry\"",
        "https://www.mindtools.com/at7k8my/porter-s-five-forces/",
        "MindTools' guide to Porter's original 1979 model, with a template."
      ),
      .strategy_tool_card(
        "VRIO Analysis",
        "you need to assess whether a specific resource or capability is a genuine source of sustained competitive advantage.",
        "a data table: one row per resource, columns for Valuable/Rare/Inimitable/Organized and the resulting competitive implication.",
        "\"Run a VRIO analysis on our proprietary logistics network\"",
        "https://www.mindtools.com/your-toolkit/strategy-analysis/vrio-analysis/",
        "MindTools' guide to Jay Barney's resource-based-view framework."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Porter's Value Chain",
        "you need to map where value is created (or lost) across a firm's primary and support activities.",
        "a dedicated diagram: 4 support-activity bars along the top, 5 primary-activity arrow segments along the bottom, plus a margin wedge.",
        "\"Map the value chain of our furniture manufacturing business\"",
        "https://www.mindtools.com/alph8wv/what-is-porters-value-chain/",
        "MindTools' explanation of Porter's 1985 \"Competitive Advantage\" concept."
      ),
      box(title = "Moving to Competitive Positioning", status = "info", solidHeader = TRUE, width = 6,
          p("Once you understand the situation, the Competitive Positioning frameworks below help you decide ",
            "where and how to compete.")
      )
    ),

    .strategy_group_header("COMPETITIVE POSITIONING", "Deciding where to compete and how to win against competitors."),
    fluidRow(
      .strategy_tool_card(
        "BCG Growth-Share Matrix",
        "you need to prioritize investment across a portfolio of products or business units based on market growth and relative share.",
        "a 2x2 quadrant: Stars, Question Marks, Cash Cows, Dogs.",
        "\"Map our product portfolio on a BCG growth-share matrix\"",
        "https://www.bcg.com/about/overview/our-history/growth-share-matrix",
        "The Boston Consulting Group's own page on the matrix they created in 1968."
      ),
      .strategy_tool_card(
        "GE-McKinsey Nine-Box Matrix",
        "you need a more nuanced portfolio view than BCG's simple 2x2, weighing industry attractiveness against business unit strength.",
        "a 3x3 grid with two labeled axes.",
        "\"Build a GE-McKinsey matrix for our three regional business units\"",
        "https://www.mindtools.com/a1lzwol/ge-mckinsey-matrix/",
        "MindTools' guide, with a free downloadable template."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Ansoff Matrix",
        "you're deciding a growth strategy along the products/markets dimensions.",
        "a 2x2 quadrant: Market Penetration, Product Development, Market Development, Diversification.",
        "\"Build an Ansoff matrix for our growth options in the next 3 years\"",
        "https://www.mindtools.com/a2gy5ya/the-ansoff-matrix/",
        "MindTools' guide to Igor Ansoff's original 1957 HBR framework."
      ),
      .strategy_tool_card(
        "Porter's Generic Strategies",
        "you're deciding the basis of competitive advantage: cost or differentiation, broad or narrow scope.",
        "a 2x2 quadrant: Cost Leadership, Differentiation, Cost Focus, Differentiation Focus.",
        "\"Which generic strategy fits our boutique coffee brand?\"",
        "https://www.mindtools.com/azb8kpl/porters-generic-strategies/",
        "MindTools' guide to Porter's three (four, with Focus split) generic strategies."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "TOWS Matrix",
        "you want to move from SWOT's raw analysis to concrete action strategies (the follow-up to a SWOT).",
        "a 3x3 grid where the 4 interior cells hold SO/WO/ST/WT strategy combinations.",
        "\"Turn our SWOT into a TOWS matrix with concrete strategies\"",
        "https://www.mindtools.com/auqstul/the-tows-matrix/",
        "MindTools' explanation of how TOWS extends and differs from SWOT."
      ),
      .strategy_tool_card(
        "Blue Ocean ERRC Grid",
        "you want to break from head-to-head competition by rethinking which factors of competition to change.",
        "a single row of 4 cells: Eliminate, Reduce, Raise, Create.",
        "\"Build a Blue Ocean ERRC grid for reinventing budget air travel\"",
        "https://www.blueoceanstrategy.com/tools/errc-grid/",
        "The official Blue Ocean Strategy site (Kim & Mauborgne) explaining the grid and its benefits."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Blue Ocean Value Curve",
        "you want to visually compare your strategic profile against competitors across the industry's key factors of competition.",
        "a line chart - each competitor is a series, industry factors are the shared x-axis.",
        "\"Chart our value curve against traditional airlines for a budget carrier strategy\"",
        "https://www.blueoceanstrategy.com/tools/strategy-canvas/",
        "The official Blue Ocean Strategy site's page on the Strategy Canvas / value curve tool."
      ),
      box(title = "Moving to Business Model & Design", status = "info", solidHeader = TRUE, width = 6,
          p("Once you've picked a competitive position, the Business Model frameworks below help you design ",
            "how the business actually captures value.")
      )
    ),

    .strategy_group_header("BUSINESS MODEL & DESIGN", "Designing how the business creates, delivers, and captures value."),
    fluidRow(
      .strategy_tool_card(
        "Business Model Canvas",
        "you need a complete, one-page view of how a business creates and captures value.",
        "the classic 9-block canvas in its standard fixed layout.",
        "\"Build a Business Model Canvas for a subscription meal-kit startup\"",
        "https://www.strategyzer.com/library/the-business-model-canvas",
        "Strategyzer's official page (Alex Osterwalder's own company) with the downloadable template."
      ),
      .strategy_tool_card(
        "Lean Canvas",
        "you're validating an early-stage startup idea and need to focus on problem/solution fit over infrastructure.",
        "the same 9-block canvas layout, with Lean Canvas's problem/solution-focused blocks instead of BMC's.",
        "\"Build a Lean Canvas for a B2B SaaS idea in freight logistics\"",
        "https://www.leanfoundry.com/tools/lean-canvas",
        "Ash Maurya's own site (creator of the Lean Canvas) explaining the tool and its blocks."
      )
    ),

    .strategy_group_header("DECISION-MAKING & PROCESS", "Structuring how a decision or process actually gets made."),
    fluidRow(
      .strategy_tool_card(
        "Frame-Diagnose-Choose-Act",
        "you need to structure a specific strategic decision process step by step.",
        "a 4-box left-to-right sequence.",
        "\"Walk through Frame-Diagnose-Choose-Act for whether to acquire a competitor\"",
        "https://www.argumentree.com/blog/decision-quality-chain/",
        "An overview of the Decision Quality tradition (Howard, Spetzler) this framing/diagnosis approach descends from."
      ),
      .strategy_tool_card(
        "PDCA Cycle",
        "you're running a continuous improvement loop and want to show its cyclical nature.",
        "a radial wheel with 4 segments: Plan, Do, Check, Act.",
        "\"Show our quality improvement process as a PDCA cycle\"",
        "https://asq.org/quality-resources/pdca-cycle",
        "ASQ's official explanation of the Shewhart/Deming Plan-Do-Check-Act cycle."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Weighted Decision Matrix",
        "you're comparing several options against multiple weighted criteria and want the raw scores laid out clearly.",
        "a data table: criteria (with weights) as rows, options as columns.",
        "\"Compare 3 office locations using a weighted decision matrix\"",
        "https://www.mindtools.com/aksic2i/decision-matrix-analysis/",
        "MindTools' guide to Decision Matrix Analysis (a form of Multi-Criteria Decision Analysis)."
      ),
      .strategy_tool_card(
        "Decision Tree (expected value)",
        paste("you face a choice whose results depend on uncertain events - an investment, a launch, a bid, a staged project - and",
              "you can put rough probabilities and money values on the outcomes. In Generate Diagram you can add optional settings and then edit every node and see expected values, risk and critical probabilities."),
        paste("left to right: squares for decisions, circles for chance events, triangles for end payoffs, probabilities and costs on the",
              "branches. The app calculates the expected value at every node, highlights the recommended plan, and shows the risk of",
              "each option and the probability at which the best option would change."),
        "\"Should we expand the business unit (40% chance of 2.5m profit, else an 800k loss), launch a shower gel line, or do nothing?\"",
        "https://www.mindtools.com/dectree.html",
        "MindTools' step-by-step guide to drawing and evaluating decision trees."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Hard Decision Questions Wheel (20 questions)",
        paste("you face a hard, often qualitative decision - a pivot, exiting a business, a key hire, a big commitment - and want to stress-test it",
              "before deciding. It complements the numbers-based tools above: use it first to frame the decision, then a Decision Tree or",
              "Weighted Decision Matrix if the options can be scored. In Generate Diagram you can add the options, the deadline and who decides,",
              "or load a blank wheel and answer it yourself."),
        paste("a round wheel of 20 slices in four angles of analysis - Problem & Purpose, Facts & Options, Risks & Costs, People & Action.",
              "Each slice is one fixed question with a status dot (clear, partly answered, open). Click a slice, a centre section or the middle",
              "for a pop-up with the answer for your decision, next steps, why the question matters, how to answer it well and the warning sign.",
              "The middle shows how many questions are clearly answered and the verdict: decide now, test first or wait."),
        "\"Should we exit our memory chip business and bet the company on microprocessors? We are losing share to cheaper Japanese rivals.\"",
        "https://www.npr.org/2012/04/06/150057676/intel-legends-moore-and-grove-making-it-last",
        "NPR's interview with Andy Grove and Gordon Moore, retelling the 1985 question behind \"What would my replacement do?\" (slice 10)."
      ),
      box(title = "Try the wheel: click any slice", status = "primary", solidHeader = TRUE, width = 6,
          p(style = "font-size: 12.5px;",
            "The 20 questions, by angle of analysis. Andy Grove asked Gordon Moore in 1985: \"If we got kicked out and the board brought ",
            "in a new CEO, what do you think he would do?\" - condensed to \"What would my replacement do?\". The full checklist is adapted ",
            "from a 20-question list shared by CEO coach Eric Partaker; the context in each pop-up is this app's own."),
          render_question_wheel(NULL, show_list = FALSE),
          tags$table(class = "table table-condensed", style = "font-size: 12.5px; margin-top: 8px;",
            tags$thead(tags$tr(tags$th("Angle"), tags$th("What it checks"), tags$th("Questions"))),
            tags$tbody(lapply(QW_QUADRANT_ORDER, function(p) {
              qd <- QW_QUADRANTS[[p]]
              idx <- which(vapply(QW_QUESTIONS, function(q) q$quad == p, TRUE))
              tags$tr(tags$td(tags$strong(style = paste0("color:", qd$line), qd$name)), tags$td(qd$angle),
                      tags$td(paste(sprintf("%d", idx), collapse = ", ")))
            })))
      )
    ),
    fluidRow(
      box(title = "Moving to Organizational Alignment", status = "info", solidHeader = TRUE, width = 6,
          p("Once a decision is made, the Organizational frameworks below help align the people and structure ",
            "needed to execute it.")
      )
    ),

    .strategy_group_header("ORGANIZATIONAL ALIGNMENT", "Aligning structure, systems, and people around the strategy."),
    fluidRow(
      .strategy_tool_card(
        "McKinsey 7S Framework",
        "you need to assess whether an organization's structure, systems, and culture are aligned with its strategy.",
        "a hub-and-spoke network - Shared Values is the hub, the other 6 S's are the spokes.",
        "\"Assess organizational alignment for our post-merger integration using the 7S framework\"",
        "https://www.mckinsey.com/capabilities/strategy-and-corporate-finance/our-insights/enduring-ideas-the-7-s-framework",
        "McKinsey's own \"Enduring Ideas\" page on the framework it originated."
      ),
      .strategy_tool_card(
        "RACI Matrix",
        "you need to clarify who is Responsible, Accountable, Consulted, and Informed across a set of tasks.",
        "a data table: tasks as rows, roles as columns, one letter per cell.",
        "\"Build a RACI matrix for our product launch project\"",
        "https://www.mindtools.com/agn584l/the-raci-matrix/",
        "MindTools' guide to building and using a RACI matrix."
      )
    ),

    .strategy_group_header("TIMING & LIFECYCLE", "Understanding how markets, products, and decisions evolve over time."),
    fluidRow(
      .strategy_tool_card(
        "Disruptive Innovation Curve",
        "you want to show how a disruptor's performance trajectory could overtake an incumbent's.",
        "a line chart with 2-3 series (Incumbent, Disruptor, optionally Mainstream Needs) over time.",
        "\"Chart the disruptive innovation trajectory of streaming vs. cable TV\"",
        "https://hbr.org/2015/12/what-is-disruptive-innovation",
        "Clayton Christensen's own HBR article clarifying what disruption theory does and doesn't mean."
      ),
      .strategy_tool_card(
        "Product Lifecycle Curve",
        "you want to show where a product sits in its Introduction/Growth/Maturity/Decline journey.",
        "a single S-curve line chart with the 4 stages labeled.",
        "\"Show the product lifecycle stage of our flagship smartphone line\"",
        "https://www.mindtools.com/ac1f1zt/the-product-life-cycle/",
        "MindTools' explanation of the 4 stages and how to extend the profitable ones."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Technology Adoption Lifecycle",
        "you need to segment your market by adoption behavior (Innovators through Laggards).",
        "a 5-bar bell-curve-shaped bar chart in fixed order.",
        "\"Segment our EV charging network customers by technology adoption lifecycle\"",
        "https://www.britannica.com/topic/diffusion-of-innovations",
        "Encyclopedia Britannica's overview of Everett Rogers' Diffusion of Innovations theory."
      ),
      .strategy_tool_card(
        "Trend to Commoditization",
        "you want to show how price or margin erodes across successive product generations.",
        "a bar chart with decreasing values across generations/periods.",
        "\"Chart the commoditization trend across three generations of our hardware product\"",
        "https://www.library.hbs.edu/working-knowledge/when-your-product-becomes-a-commodity",
        "Harvard Business School Working Knowledge on recognizing and responding to commoditization."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Active Waiting",
        "you're deciding whether to commit now or wait, and want to weigh the opportunity of waiting against the threat of delay.",
        "a dual-axis timeseries with two diverging series (Opportunity, Threat).",
        "\"Chart the active waiting trade-off for entering the autonomous vehicle market now vs. later\"",
        "https://hbr.org/2005/09/strategy-as-active-waiting",
        "Donald Sull's original 2005 HBR article that coined this framework."
      ),
      .strategy_tool_card(
        "Economic Profit Mobility",
        "you want to show how few companies sustain top-tier economic performance over time.",
        "a funnel narrowing through performance tiers.",
        "\"Show economic profit mobility for companies in the retail banking sector\"",
        "https://www.mckinsey.com/capabilities/strategy-and-corporate-finance/our-insights/the-strategic-yardstick-you-cant-afford-to-ignore",
        "McKinsey's original research on the economic-profit \"power curve\" this framework is based on."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Kano Model",
        "you need to classify features by how they drive customer satisfaction (basic, performance, or delighter).",
        "a line chart with 3 differently-shaped curves (flat, linear, exponential).",
        "\"Apply the Kano model to prioritize features for our ride-sharing app\"",
        "https://asq.org/quality-resources/kano-model",
        "ASQ's explanation of Dr. Noriaki Kano's model and its three levels of customer expectation."
      ),
      box(title = "Moving to Foundational", status = "info", solidHeader = TRUE, width = 6,
          p("The Foundational frameworks below sit underneath everything else - they frame the purpose and ",
            "overall shape of a strategy itself.")
      )
    ),

    .strategy_group_header("FOUNDATIONAL", "The most fundamental framing tools - purpose, planning cadence, and the shape of a strategy itself."),
    fluidRow(
      .strategy_tool_card(
        "Purpose of Strategy Pyramid",
        "you want to show how a company's fundamental purpose cascades down into concrete initiatives.",
        "a small ordered vertical stack, most abstract at top.",
        "\"Show how our company purpose cascades down to this quarter's initiatives\"",
        "https://www.mindtools.com/ayh8f1j/pyramid-of-purpose/",
        "MindTools' explanation of the Pyramid of Purpose technique."
      ),
      .strategy_tool_card(
        "Strategic Planning Wheel",
        "you want to show the phases of a recurring strategic planning cycle.",
        "a radial wheel with 5-8 segments in clockwise order.",
        "\"Build a strategic planning wheel with our 6 annual planning phases\"",
        "https://www.thestrategyinstitute.org/insights/6-key-phases-of-the-strategic-planning-process",
        "The Strategy Institute's overview of the recurring phases in a strategic planning cycle."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Strategy Diamond",
        "you want a complete, five-element view of a strategy: where to play, how to get there, how to win, sequencing, and returns.",
        "a radial wheel with exactly 5 fixed segments (Arenas, Vehicles, Differentiators, Staging, Economic Logic).",
        "\"Build a Strategy Diamond for our international expansion plan\"",
        "https://www.mindtools.com/a4gs53f/hambrick-and-fredricksons-strategy-diamond/",
        "MindTools' guide to Hambrick and Fredrickson's original 2001 model."
      ),
      box(title = "Still not sure?", status = "info", solidHeader = TRUE, width = 6,
          p("If you know the framework's name, just say it in your request - e.g. \"Build a SWOT for...\" - and ",
            "pick the matching Group + Framework from the dropdowns above. The Editing Tool fills in the content; the ",
            "Framework you pick fixes the exact structure.")
      )
    ),

    # ---- 1.4.28: nine more frameworks, drawn by the app (R/bns/utils_render_v3.R) ----
    .strategy_group_header("PROBLEM SOLVING & SYNTHESIS", "Breaking a hard question down, testing an answer, and seeing where ideas overlap."),
    fluidRow(
      .strategy_tool_card(
        "Issue Tree (logic tree)",
        "you face a big, messy question and need to split it into smaller questions you can answer - the way management consultants structure a case. Each layer must be mutually exclusive and collectively exhaustive (MECE).",
        "a left-to-right tree in 3-4 layers with dashed layer frames, one colour per branch, a status dot and a priority star on each end question, a MECE check, and an analysis plan table ranked by priority.",
        "\"Build an issue tree for: should the client shut down its only tool manufacturing plant in Bulgaria?\"",
        "https://en.wikipedia.org/wiki/Issue_tree",
        "Wikipedia's overview of issue (logic) trees, MECE branches and their use in consulting interviews."
      ),
      .strategy_tool_card(
        "Pyramid Principle (hypothesis / idea validation)",
        "you have an answer or a hypothesis and need to check, and then show, that it holds: the governing thought on top, the supporting arguments, and the evidence under each.",
        "a pyramid that widens downwards - the governing thought, the numbered arguments with a status dot, the evidence base - a 'communicate top down' arrow, a computed verdict (validated / partly / not yet) and one card of evidence per argument.",
        "\"Validate the idea of launching a GBP 9 subscription tier next quarter as a pyramid\"",
        "https://barbaraminto.com/concept",
        "Barbara Minto's own page on the Minto Pyramid Principle."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Venn Diagram (2-8 sets)",
        "you want to show how several areas overlap - skills, markets, values, requirements - and what sits in each overlap. In Generate you choose 2 to 8 circles with a slider, say what each circle stands for and the criteria for the overlaps.",
        "coloured circles (2-8) with each set's members outside it, every overlap badged where it really is (the overlap of all sets marked with a target), and a table of each overlap, its criterion and what sits there.",
        "\"A Venn of Technology (feasibility), Business (viability) and Human values (desirability) for design innovation\"",
        "https://en.wikipedia.org/wiki/Venn_diagram",
        "Wikipedia's article on Venn diagrams and how their regions represent every combination of sets."
      ),
      box(title = "Problem solving: which one?", status = "info", solidHeader = TRUE, width = 6,
          p("Start with an ", tags$b("Issue Tree"), " to find what to analyse, use the ", tags$b("Pyramid"), " to test and present the answer, ",
            "and a ", tags$b("Venn"), " to show where different groups, skills or requirements meet."))
    ),

    .strategy_group_header("MARKETING & CUSTOMER", "Winning and keeping customers: where they drop out, and the levers you can pull."),
    fluidRow(
      .strategy_tool_card(
        "Customer Acquisition Funnel",
        "you want to see where prospects drop out between first contact and purchase, and what each customer costs to win.",
        "a funnel with the number of people at each stage; the app works out step conversion, drop-off, the biggest leak (in red), overall conversion and the customer acquisition cost from the spend per stage.",
        "\"Build our SaaS acquisition funnel for Q4 from awareness to renewal with the spend per stage\"",
        "https://en.wikipedia.org/wiki/Purchase_funnel",
        "Wikipedia's article on the purchase (marketing) funnel and the AIDA model behind it."
      ),
      .strategy_tool_card(
        "Marketing Mix (4Ps / 7Ps)",
        "you are planning how to take a product or service to market: product, price, place and promotion - plus people, process and physical evidence for a service.",
        "a radar of each P's strength today against the target, the biggest gap highlighted, and one card per P with the key decision, the actions and a strength bar.",
        "\"7Ps marketing mix for a boutique gym aimed at busy professionals\"",
        "https://en.wikipedia.org/wiki/Marketing_mix",
        "Wikipedia's article on the marketing mix (4Ps and the extended 7Ps for services)."
      )
    ),

    .strategy_group_header("SYSTEMS & OPERATIONS", "How a system behaves over time, and how goods flow from raw materials to the customer."),
    fluidRow(
      .strategy_tool_card(
        "Systems Thinking Feedback Loop",
        "a problem keeps coming back or a fix makes things worse, and you want to see the loop that causes it and where to intervene.",
        "3-8 stages on a circle joined by arrows marked + (same direction) or \u2212 (opposite) and delay marks; the app decides whether the loop is reinforcing (R) or balancing (B), lists the links and the leverage points.",
        "\"Feedback loop: how a calls-per-agent target made customer complaints worse\"",
        "https://en.wikipedia.org/wiki/Causal_loop_diagram",
        "Wikipedia's article on causal loop diagrams, link polarity and reinforcing / balancing loops."
      ),
      .strategy_tool_card(
        "Supply Chain Map (hexagon flow)",
        "you want a clear picture of the stages from raw materials to the end customer, how long each takes and where the risk is.",
        "coloured hexagons joined by a zig-zag path, an icon and a callout per stage, high-risk stages flagged, then the end-to-end lead time as a bar with the longest stage (the bottleneck) outlined, and a stage table.",
        "\"Supply chain map for our smart kettle, from raw materials in Asia to UK customers, with lead times\"",
        "https://en.wikipedia.org/wiki/Supply_chain",
        "Wikipedia's overview of supply chains and their stages."
      )
    ),

    .strategy_group_header("ALSO NEW IN EXISTING GROUPS", "Competitive Positioning: the Experience Curve and the Spider / Radar Analysis. Organizational Alignment: the Balanced Scorecard Strategy Map."),
    fluidRow(
      .strategy_tool_card(
        "Experience Curve (Henderson / BCG)",
        "you want to know how fast unit cost falls as cumulative volume grows - for you and your competitors - and what that means for pricing and market share.",
        "unit cost against cumulative volume on log-log axes, the fitted line per company (dashed beyond the latest point = forecast); the app computes the progress ratio, the cost cut per doubling, the fit and the forecast cost at 2x and 4x volume.",
        "\"Experience curve for battery packs: our company vs our main competitor since 2019\"",
        "https://en.wikipedia.org/wiki/Experience_curve_effect",
        "Wikipedia's article on experience curve effects, including Bruce Henderson's work at BCG."
      ),
      .strategy_tool_card(
        "Balanced Scorecard Strategy Map",
        "you need to link strategic objectives across the four perspectives and track the KPI behind each.",
        "four perspective bands (Financial, Customer, Internal process, Learning & growth), objectives joined by cause-and-effect arrows, a status dot and the KPI in each box, then a scorecard table with % of target and initiatives.",
        "\"Strategy map for a regional bank growing profitable SME lending\"",
        "https://en.wikipedia.org/wiki/Balanced_scorecard",
        "Wikipedia's article on the Balanced Scorecard and strategy maps (Kaplan and Norton)."
      )
    ),
    fluidRow(
      .strategy_tool_card(
        "Spider / Radar Analysis (3-16 axes)",
        "you want to compare yourself with rivals, a benchmark or a target across many criteria at once and see where the gaps are (choose 3 to 16 axes with the slider on the Generate tab).",
        "a spider web with one shape per profile (yours shaded, the target dashed), axis groups as coloured arcs and the scale of every axis; the app turns each value into 0-100 (reversed where lower is better), weights the axes and works out the overall score, the coverage, the profile shape, your strengths and weaknesses and the gap to the best rival and to the target on each axis.",
        "\"Spider analysis of our online grocery service against two rivals and our 2027 target on 10 customer criteria\"",
        "https://en.wikipedia.org/wiki/Radar_chart",
        "Wikipedia's article on radar (spider) charts and how to read them."
      )
    ),
    fluidRow(
      box(title = "Looking for the Pareto chart, the histogram or the BCG matrix?", status = "info", solidHeader = TRUE, width = 12,
          p("The ", tags$b("BCG Growth-Share Matrix"), " is in Competitive Positioning above. The ", tags$b("Pareto chart"), " and the ",
            tags$b("Histogram"), " are quality tools, so they live in ", tags$b("Six Sigma (Analyse and Measure)"), ", with the Six Sigma ",
            tags$b("Balanced Scorecard"), " in Control. The Home recommender finds all of them."))
    )
  )
}

# ==== Server =======================================================================================

diagram_tool_guide_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    # Static reference guide - no server logic needed.
  })
}
