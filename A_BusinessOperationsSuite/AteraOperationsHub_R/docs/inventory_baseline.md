| # | Main tab group | Tab | Horizontal tab | Visualisation | How it is drawn | Complexity | Quality | Main weakness |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Knowledge & Library | Library | Links Map | Map of links between saved items | SVG network | 2 | 3 | Fixed 760 px width; no grouping by suite |
| 2 | Knowledge & Library | Book Summaries | Visualise | Chapter cards (summary, formula, reference, numbers) | HTML cards | 2 | 3 | URLs from memory; very long pages |
| 3 | Knowledge & Library | Book Summaries | Visualise | Numeric data by chapter | Plotly | 2 | 3 | Default Plotly |
| 4 | Knowledge & Library | Book Summaries | Visualise | Book KPI tiles (chapters, sections, entries, average) | Value boxes | 1 | 3 |  |
| 5 | Knowledge & Library | Comparison Tables | Table Viewer (preview also in Generate) | Comparison table, rows x columns, optional LaTeX | HTML table, column-width slider | 2 | 3 | Wide tables hide columns when saved |
| 6 | Knowledge & Library | Comparison Tables | Table Viewer | Table KPI tiles (rows, columns, dimensions) | Value boxes | 1 | 3 |  |
| 7 | Knowledge & Library | Mind Maps | Visualise (preview also in Generate and Edit) | Mind map tree with cross-links | D3 tree | 3 | 3 (seen) | Leaf labels generic, content hidden; cross-links cut across the map |
| 8 | Knowledge & Library | Mind Maps | Message Hierarchy | Pyramid-principle message map | D3 tree (mind-map look) | 3 | 3 | No pyramid layout |
| 9 | Knowledge & Library | Knowledge Graphs | D3 Graph (preview also in Generate and Edit) | Knowledge graph, colours by type, legend | D3 force layout | 4 | 3 (seen) | PDF splits through nodes; edge labels overlap |
| 10 | Knowledge & Library | Knowledge Graphs | Cytoscape Graph | Knowledge graph, Cytoscape layouts | Cytoscape.js | 4 | 3 | Different look and colours from D3 |
| 11 | Knowledge & Library | Sankey Flows | Visualise (check also in Generate) | Multi-column Sankey flow | Sankey SVG | 4 | 3 | Own colour map; crowded above 8 nodes a column |
| 12 | Strategy & Analysis | Business Model Canvas | View Canvas | Business Model Canvas (9 blocks) | Canvas view | 2 | 3 | Free text; duplicates framework BMC |
| 13 | Strategy & Analysis | Disciplined Ent. Canvas | View Canvas | Disciplined Entrepreneurship Canvas (10 sections) | Canvas view | 2 | 3 | Free text, no length rule |
| 14 | Strategy & Analysis | Disciplined Ent. Roadmap | View Roadmap | Disciplined Entrepreneurship 24-step Roadmap | Roadmap view | 3 | 3 | Long; non-streaming call can time out |
| 15 | Strategy & Analysis | Strategic Analysis | Visualise | Rules Table (rule / rationale / example) [Rules & Guidelines] | Custom HTML table | 2 | 2 (seen) | Saved file shows only the Rule column |
| 16 | Strategy & Analysis | Strategic Analysis | Visualise | SWOT Analysis [Situational Analysis] | render_v2 grid | 2 | 4 |  |
| 17 | Strategy & Analysis | Strategic Analysis | Visualise | PESTEL Analysis [Situational Analysis] | render_v2 grid | 2 | 4 | No item count in prompt |
| 18 | Strategy & Analysis | Strategic Analysis | Visualise | Porter's Five Forces [Situational Analysis] | SVG network | 3 | 3 | Older SVG look |
| 19 | Strategy & Analysis | Strategic Analysis | Visualise | VRIO Analysis [Situational Analysis] | render_v2 table | 2 | 4 |  |
| 20 | Strategy & Analysis | Strategic Analysis | Visualise | Porter's Value Chain [Situational Analysis] | Custom HTML | 3 | 3 | Older look |
| 21 | Strategy & Analysis | Strategic Analysis | Visualise | BCG Growth-Share Matrix [Competitive Positioning] | render_v2 quadrant | 3 | 4 |  |
| 22 | Strategy & Analysis | Strategic Analysis | Visualise | GE-McKinsey Nine-Box Matrix [Competitive Positioning] | render_v2 grid | 3 | 4 | Prompt asks 9 distinct colours from 5 |
| 23 | Strategy & Analysis | Strategic Analysis | Visualise | Ansoff Matrix [Competitive Positioning] | render_v2 quadrant | 2 | 4 |  |
| 24 | Strategy & Analysis | Strategic Analysis | Visualise | Porter's Generic Strategies [Competitive Positioning] | render_v2 quadrant | 2 | 4 |  |
| 25 | Strategy & Analysis | Strategic Analysis | Visualise | TOWS Matrix [Competitive Positioning] | render_v2 table | 3 | 4 |  |
| 26 | Strategy & Analysis | Strategic Analysis | Visualise | Blue Ocean ERRC Grid [Competitive Positioning] | render_v2 grid | 2 | 4 |  |
| 27 | Strategy & Analysis | Strategic Analysis | Visualise | Blue Ocean Value Curve [Competitive Positioning] | Plotly line | 3 | 2 | Default Plotly, no annotations |
| 28 | Strategy & Analysis | Strategic Analysis | Visualise | Business Model Canvas [Business Model & Design] | HTML canvas grid | 2 | 3 | Second BMC generator |
| 29 | Strategy & Analysis | Strategic Analysis | Visualise | Lean Canvas [Business Model & Design] | HTML canvas grid | 2 | 3 | Older look |
| 30 | Strategy & Analysis | Strategic Analysis | Visualise | Frame-Diagnose-Choose-Act Process [Decision-Making & Process] | HTML linear flow | 2 | 3 | Older look |
| 31 | Strategy & Analysis | Strategic Analysis | Visualise | PDCA Cycle (Plan-Do-Check-Act) [Decision-Making & Process] | SVG ring | 2 | 3 | Own colour map |
| 32 | Strategy & Analysis | Strategic Analysis | Visualise | Weighted Decision Matrix [Decision-Making & Process] | render_v2, totals computed | 4 | 4 |  |
| 33 | Strategy & Analysis | Strategic Analysis | Visualise | Decision Tree (expected value) [Decision-Making & Process] | Dedicated SVG tree, EV computed | 5 | 4 | Not yet seen saved |
| 34 | Strategy & Analysis | Strategic Analysis | Visualise | Hard Decision Questions Wheel (20 questions) [Decision-Making & Process] | Dedicated wheel | 4 | 4 |  |
| 35 | Strategy & Analysis | Strategic Analysis | Visualise | McKinsey 7S Framework [Organizational Alignment] | SVG network | 3 | 3 | Older SVG look |
| 36 | Strategy & Analysis | Strategic Analysis | Visualise | RACI Matrix [Organizational Alignment] | render_v2 table, RACI chips | 2 | 4 |  |
| 37 | Strategy & Analysis | Strategic Analysis | Visualise | Disruptive Innovation Curve [Timing & Lifecycle] | Plotly line | 3 | 2 | Labels and notes dropped |
| 38 | Strategy & Analysis | Strategic Analysis | Visualise | Product Lifecycle Curve [Timing & Lifecycle] | Plotly line | 3 | 2 (seen) | No axis titles, phases, notes or source |
| 39 | Strategy & Analysis | Strategic Analysis | Visualise | Technology Adoption Lifecycle [Timing & Lifecycle] | Plotly bar | 3 | 2 | Default Plotly |
| 40 | Strategy & Analysis | Strategic Analysis | Visualise | Trend to Commoditization [Timing & Lifecycle] | Plotly bar | 2 | 2 | Default Plotly |
| 41 | Strategy & Analysis | Strategic Analysis | Visualise | Active Waiting (Opportunity vs. Threat) [Timing & Lifecycle] | Plotly dual-axis | 3 | 2 | Default Plotly |
| 42 | Strategy & Analysis | Strategic Analysis | Visualise | Economic Profit Mobility Funnel [Timing & Lifecycle] | Plotly funnel | 2 | 2 | Default Plotly |
| 43 | Strategy & Analysis | Strategic Analysis | Visualise | Kano Model [Timing & Lifecycle] | Plotly line | 3 | 2 | Default Plotly |
| 44 | Strategy & Analysis | Strategic Analysis | Visualise | Purpose of Strategy Pyramid [Foundational] | HTML stacked list | 2 | 3 | Drawn as a list, not a pyramid |
| 45 | Strategy & Analysis | Strategic Analysis | Visualise | Strategic Planning Wheel [Foundational] | SVG ring | 2 | 3 | Own colour map |
| 46 | Strategy & Analysis | Strategic Analysis | Visualise | Strategy Diamond [Foundational] | SVG radial | 3 | 3 | Older SVG look |
| 47 | Strategy & Analysis | Strategic Analysis | Visualise (decision-tree workbench) | Risk profile of each first option | HTML table, computed | 3 | 4 |  |
| 48 | Strategy & Analysis | Strategic Analysis | Visualise (decision-tree workbench) | Critical-probability curve | SVG line, computed | 3 | 4 |  |
| 49 | Strategy & Analysis | Strategic Analysis | Visualise (decision-tree workbench) | Critical-probability table | HTML table, computed | 2 | 4 |  |
| 50 | Strategy & Analysis | Strategic Analysis | Visualise (decision-tree workbench) | Value-sensitivity table (how wrong can the numbers be) | HTML table, computed | 2 | 4 |  |
| 51 | Strategy & Analysis | Strategic Analysis | Generate | Questions-wheel fill-in template preview | Wheel renderer | 3 | 4 |  |
| 52 | Strategy & Analysis | Strategic Analysis | Business Consulting | Loaded strategy or Six Sigma diagram shown as context | As in Visualise | 2 | as source | Duplicate view, no Save bar of its own |
| 53 | Strategy & Analysis | Six Sigma | Visualise | DMAIC Process Flow [Framework Overview] | HTML flow | 2 | 3 | Older look |
| 54 | Strategy & Analysis | Six Sigma | Visualise | DMADV Process Flow (Design for Six Sigma) [Framework Overview] | HTML flow | 2 | 3 | Older look |
| 55 | Strategy & Analysis | Six Sigma | Visualise | Six Sigma Roles Hierarchy [Framework Overview] | HTML | 2 | 3 | Boxes, not a hierarchy |
| 56 | Strategy & Analysis | Six Sigma | Visualise | SIPOC Diagram [Define] | render_v2 columns | 2 | 4 |  |
| 57 | Strategy & Analysis | Six Sigma | Visualise | CTQ Tree (Critical-to-Quality) [Define] | SVG tree | 3 | 3 | Same renderer as CRT |
| 58 | Strategy & Analysis | Six Sigma | Visualise | Stakeholder Analysis (Power/Interest Grid) [Define] | render_v2 grid | 3 | 4 |  |
| 59 | Strategy & Analysis | Six Sigma | Visualise | Voice of the Customer Tree [Define] | SVG tree | 3 | 3 | Same renderer as CRT |
| 60 | Strategy & Analysis | Six Sigma | Visualise | Cost of Quality [Define] | render_v2 columns | 2 | 4 |  |
| 61 | Strategy & Analysis | Six Sigma | Visualise | Process Map / Flowchart [Measure] | HTML | 3 | 3 | No real flowchart shapes |
| 62 | Strategy & Analysis | Six Sigma | Visualise | Gage R&R (Measurement System Analysis) [Measure] | Plotly | 4 | 3 | Default Plotly |
| 63 | Strategy & Analysis | Six Sigma | Visualise | House of Quality (QFD) [Measure] | render_v2 table | 4 | 3 | Table, no roof |
| 64 | Strategy & Analysis | Six Sigma | Visualise | Check Sheet [Measure] | render_v2 table | 2 | 4 |  |
| 65 | Strategy & Analysis | Six Sigma | Visualise | Histogram [Measure] | Plotly | 3 | 3 | Default Plotly |
| 66 | Strategy & Analysis | Six Sigma | Visualise | Scatter Plot (Correlation Analysis) [Measure] | Plotly | 3 | 3 | Default Plotly |
| 67 | Strategy & Analysis | Six Sigma | Visualise | Fishbone / Ishikawa Diagram [Analyse] | SVG, computed bones | 4 | 3 | Own colour map |
| 68 | Strategy & Analysis | Six Sigma | Visualise | Five Whys [Analyse] | render_v2 chain | 2 | 4 |  |
| 69 | Strategy & Analysis | Six Sigma | Visualise | Pareto Chart [Analyse] | Plotly | 3 | 3 | Default Plotly |
| 70 | Strategy & Analysis | Six Sigma | Visualise | FMEA (Failure Mode & Effects Analysis) [Analyse] | HTML table, RPN | 3 | 3 | Older table look |
| 71 | Strategy & Analysis | Six Sigma | Visualise | Current Reality Tree [Analyse] | SVG tree | 4 | 1 (seen) | All nodes hung off one effect; boxes cut off |
| 72 | Strategy & Analysis | Six Sigma | Visualise | Spaghetti Diagram (Movement Path) [Analyse] | SVG floor plan, distances computed | 4 | 3 | New, not yet seen |
| 73 | Strategy & Analysis | Six Sigma | Visualise | Pugh Decision Matrix [Improve] | HTML table | 3 | 3 | Older table look |
| 74 | Strategy & Analysis | Six Sigma | Visualise | DOE Factorial Design Table [Improve] | render_v2 table | 3 | 4 |  |
| 75 | Strategy & Analysis | Six Sigma | Visualise | 5S Workplace Organisation [Improve] | HTML | 2 | 3 | Older look |
| 76 | Strategy & Analysis | Six Sigma | Visualise | Seven Deadly Wastes [Improve] | render_v2 columns | 2 | 4 |  |
| 77 | Strategy & Analysis | Six Sigma | Visualise | Five Lean Principles [Improve] | HTML | 2 | 3 | Older look |
| 78 | Strategy & Analysis | Six Sigma | Visualise | Poka-Yoke Devices (Error Proofing) [Improve] | render_v2 table | 2 | 4 |  |
| 79 | Strategy & Analysis | Six Sigma | Visualise | SMED (Single-Minute Exchange of Dies) [Improve] | render_v2 table | 3 | 4 |  |
| 80 | Strategy & Analysis | Six Sigma | Visualise | Chaku-Chaku Flow [Improve] | HTML flow | 2 | 3 | Older look |
| 81 | Strategy & Analysis | Six Sigma | Visualise | Control Chart (Individuals / X-bar / p) [Control] | Plotly | 4 | 3 | Default Plotly |
| 82 | Strategy & Analysis | Six Sigma | Visualise | Balanced Scorecard [Control] | render_v2 quadrant | 2 | 4 |  |
| 83 | Strategy & Analysis | Six Sigma | Visualise | Andon Status Board [Control] | render_v2 columns | 2 | 4 |  |
| 84 | Strategy & Analysis | Six Sigma | Visualise | Normal Distribution (Central Limit Theorem) [Data Analysis] | Plotly | 3 | 3 | Default Plotly |
| 85 | Strategy & Analysis | Six Sigma | Visualise | Process Capability (Cp/Cpk) [Data Analysis] | Plotly | 4 | 3 | Default Plotly |
| 86 | Technical Designs | Architectures & Patterns | Design Guide | Design cards and an example diagram | Design renderer | 2 | 3 |  |
| 87 | Technical Designs | Architectures & Patterns | ML / GenAI | Retrieval-Augmented Generation (RAG) | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 88 | Technical Designs | Architectures & Patterns | ML / GenAI | Agentic / Tool-Using LLM System | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 89 | Technical Designs | Architectures & Patterns | ML / GenAI | Real-Time ML Pipeline with Feature Store | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 90 | Technical Designs | Architectures & Patterns | ML / GenAI | Batch ML Pipeline (MLOps training and scoring) | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 91 | Technical Designs | Architectures & Patterns | ML / GenAI | Custom design (your own name and brief) | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 92 | Technical Designs | Architectures & Patterns | Data Processing | Lambda Architecture | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 93 | Technical Designs | Architectures & Patterns | Data Processing | Kappa Architecture | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 94 | Technical Designs | Architectures & Patterns | Data Processing | Medallion Lakehouse (Bronze / Silver / Gold) | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 95 | Technical Designs | Architectures & Patterns | Data Processing | Event-Driven / Change Data Capture Pipeline | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 96 | Technical Designs | Architectures & Patterns | Data Processing | Custom design (your own name and brief) | Layered diagram, 3 sizes | 4 | 3 | Saved under design family |
| 97 | Technical Designs | Architectures & Patterns | Software Patterns | Factory (Factory Method / Abstract Factory) | Class diagram, 3 sizes | 4 | 3 | Saved under design family |
| 98 | Technical Designs | Architectures & Patterns | Software Patterns | Strategy | Class diagram, 3 sizes | 4 | 3 | Saved under design family |
| 99 | Technical Designs | Architectures & Patterns | Software Patterns | Observer (Publish / Subscribe) | Class diagram, 3 sizes | 4 | 3 | Saved under design family |
| 100 | Technical Designs | Architectures & Patterns | Software Patterns | Adapter and Facade | Class diagram, 3 sizes | 4 | 3 | Saved under design family |
| 101 | Technical Designs | Architectures & Patterns | Software Patterns | Custom design (your own name and brief) | Class diagram, 3 sizes | 4 | 3 | Saved under design family |
| 102 | Technical Designs | Algorithms | Select, Generate and Visualise | Arrays and Hashing | Layered diagram, 3 sizes | 4 | 3 |  |
| 103 | Technical Designs | Algorithms | Select, Generate and Visualise | Two Pointers | Layered diagram, 3 sizes | 4 | 3 |  |
| 104 | Technical Designs | Algorithms | Select, Generate and Visualise | Sliding Window | Layered diagram, 3 sizes | 4 | 3 |  |
| 105 | Technical Designs | Algorithms | Select, Generate and Visualise | Stack and Monotonic Stack | Layered diagram, 3 sizes | 4 | 3 |  |
| 106 | Technical Designs | Algorithms | Select, Generate and Visualise | Binary Search | Layered diagram, 3 sizes | 4 | 3 |  |
| 107 | Technical Designs | Algorithms | Select, Generate and Visualise | Linked List | Layered diagram, 3 sizes | 4 | 3 |  |
| 108 | Technical Designs | Algorithms | Select, Generate and Visualise | Binary Trees (DFS / BFS) | Layered diagram, 3 sizes | 4 | 3 |  |
| 109 | Technical Designs | Algorithms | Select, Generate and Visualise | Tries (Prefix Tree) | Layered diagram, 3 sizes | 4 | 3 |  |
| 110 | Technical Designs | Algorithms | Select, Generate and Visualise | Heap / Priority Queue | Layered diagram, 3 sizes | 4 | 3 |  |
| 111 | Technical Designs | Algorithms | Select, Generate and Visualise | Backtracking | Layered diagram, 3 sizes | 4 | 3 |  |
| 112 | Technical Designs | Algorithms | Select, Generate and Visualise | Graphs: BFS / DFS / Connected Components | Layered diagram, 3 sizes | 4 | 3 |  |
| 113 | Technical Designs | Algorithms | Select, Generate and Visualise | Topological Sort (Course Schedule) | Layered diagram, 3 sizes | 4 | 3 |  |
| 114 | Technical Designs | Algorithms | Select, Generate and Visualise | Union-Find (Disjoint Set) | Layered diagram, 3 sizes | 4 | 3 |  |
| 115 | Technical Designs | Algorithms | Select, Generate and Visualise | Dijkstra / Shortest Path | Layered diagram, 3 sizes | 4 | 3 |  |
| 116 | Technical Designs | Algorithms | Select, Generate and Visualise | Minimum Spanning Tree (Kruskal / Prim) | Layered diagram, 3 sizes | 4 | 3 |  |
| 117 | Technical Designs | Algorithms | Select, Generate and Visualise | Dynamic Programming 1-D | Layered diagram, 3 sizes | 4 | 3 |  |
| 118 | Technical Designs | Algorithms | Select, Generate and Visualise | Dynamic Programming 2-D | Layered diagram, 3 sizes | 4 | 3 |  |
| 119 | Technical Designs | Algorithms | Select, Generate and Visualise | Greedy | Layered diagram, 3 sizes | 4 | 3 |  |
| 120 | Technical Designs | Algorithms | Select, Generate and Visualise | Intervals | Layered diagram, 3 sizes | 4 | 3 |  |
| 121 | Technical Designs | Algorithms | Select, Generate and Visualise | Math and Geometry | Layered diagram, 3 sizes | 4 | 3 |  |
| 122 | Technical Designs | Algorithms | Select, Generate and Visualise | Bit Manipulation | Layered diagram, 3 sizes | 4 | 3 |  |
| 123 | Technical Designs | Algorithms | Select, Generate and Visualise | Design: LRU / LFU Cache | Layered diagram, 3 sizes | 4 | 3 |  |
| 124 | Technical Designs | Algorithms | Select, Generate and Visualise | Design: News Feed, Rate Limiter, Top-K Stream | Layered diagram, 3 sizes | 4 | 3 |  |
| 125 | Technical Designs | Algorithms | Select, Generate and Visualise | Custom design (your own name and brief) | Layered diagram, 3 sizes | 4 | 3 |  |
| 126 | Technical Designs | Algorithms | Intro and Handbook | Algorithm handbook (pattern, signal, problems, complexity) | HTML | 1 | 4 | Static reference |
| 127 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Investors, Collaborators | Reciprocity Loop | Step network | 3 | 3 |  |
| 128 | Technical Designs | Social Dynamics | Influencing, Business, Investors, Collaborators | Commitment and Consistency Ladder | Step network | 3 | 3 |  |
| 129 | Technical Designs | Social Dynamics | Influencing, Business, Investors | Social Proof Calibration | Step network | 3 | 3 |  |
| 130 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Investors, Collaborators | Liking Engine | Step network | 3 | 3 |  |
| 131 | Technical Designs | Social Dynamics | Influencing, Business, Investors | Credible Authority Signal | Step network | 3 | 3 |  |
| 132 | Technical Designs | Social Dynamics | Influencing, Business, Investors | Honest Scarcity Framing | Step network | 3 | 3 |  |
| 133 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Collaborators | Unity and Shared Identity | Step network | 3 | 3 |  |
| 134 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Investors, Collaborators | Genuine Interest, Name and Listen Loop | Step network | 3 | 3 |  |
| 135 | Technical Designs | Social Dynamics | Influencing, Business, Investors, Collaborators | Arouse the Eager Want | Step network | 3 | 3 |  |
| 136 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Collaborators | Disagree Without Arguing | Step network | 3 | 3 |  |
| 137 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Collaborators | Ego-State Transaction Matching | Step network | 3 | 3 |  |
| 138 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Collaborators | Game Detection and Exit | Step network | 3 | 3 |  |
| 139 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Collaborators | Stroke Economy | Step network | 3 | 3 |  |
| 140 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Investors | Observation and Deduction Baseline Read | Step network | 3 | 3 |  |
| 141 | Technical Designs | Social Dynamics | Influencing, Business, Investors, Collaborators | Preparation and Pre-suasion Loop | Step network | 3 | 3 |  |
| 142 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Collaborators | Separate the People from the Problem | Step network | 3 | 3 |  |
| 143 | Technical Designs | Social Dynamics | Romantic, Business, Investors, Collaborators | Interests, Not Positions | Step network | 3 | 3 |  |
| 144 | Technical Designs | Social Dynamics | Business, Investors, Collaborators | Invent Options for Mutual Gain | Step network | 3 | 3 |  |
| 145 | Technical Designs | Social Dynamics | Business, Investors, Collaborators | Use Objective Criteria | Step network | 3 | 3 |  |
| 146 | Technical Designs | Social Dynamics | Business, Investors, Collaborators | BATNA and Walk-away Point | Step network | 3 | 3 |  |
| 147 | Technical Designs | Social Dynamics | Business, Investors, Collaborators | Decision Journal Against Resulting | Step network | 3 | 3 |  |
| 148 | Technical Designs | Social Dynamics | Business, Investors | Bet Expected-Value and Range | Step network | 3 | 3 |  |
| 149 | Technical Designs | Social Dynamics | Business, Investors, Collaborators | Pre-mortem and Backcasting | Step network | 3 | 3 |  |
| 150 | Technical Designs | Social Dynamics | Business, Investors, Collaborators | Truthseeking Group Pact | Step network | 3 | 3 |  |
| 151 | Technical Designs | Social Dynamics | Romantic, Business, Investors, Collaborators | Optimal Stopping (Look then Leap) | Step network | 3 | 3 |  |
| 152 | Technical Designs | Social Dynamics | Romantic, Business, Investors, Collaborators | Explore versus Exploit | Step network | 3 | 3 |  |
| 153 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Collaborators | Tit-for-Tat with Forgiveness | Step network | 3 | 3 |  |
| 154 | Technical Designs | Social Dynamics | Influencing, Business, Investors | Dynamic Evaluation: Material, Time, Quality | Step network | 3 | 3 |  |
| 155 | Technical Designs | Social Dynamics | Romantic, Business, Investors, Collaborators | Post-mortem and Centaur Review | Step network | 3 | 3 |  |
| 156 | Technical Designs | Social Dynamics | Influencing, Romantic, Business, Investors, Collaborators | Warmth-Competence Signal and Sparks | Step network | 3 | 3 |  |
| 157 | Technical Designs | Social Dynamics | Romantic | Attraction and Connection Funnel with Consent | Step network | 3 | 3 |  |
| 158 | Technical Designs | Social Dynamics | Influencing, Romantic | Frame Control and Value Audit | Step network | 3 | 3 |  |
| 159 | Technical Designs | Social Dynamics | Business, Investors | Fundraising Narrative Arc | Step network | 3 | 3 |  |
| 160 | Technical Designs | Social Dynamics | Business, Investors, Collaborators | Traction Proof Ladder (Build, Measure, Learn) | Step network | 3 | 3 |  |
| 161 | Technical Designs | Social Dynamics | Investors | Fundraising Sprint with Competitive Tension | Step network | 3 | 3 |  |
| 162 | Technical Designs | Social Dynamics | Influencing, Business, Investors | Investor Fit and Warm-Intro Funnel | Step network | 3 | 3 |  |
| 163 | Technical Designs | Social Dynamics | Top 36 Overview | Overview cards of the 36 algorithms | HTML | 1 | 4 | Static |
| 164 | Technical Designs | Social Dynamics | Handbook | Handbook cards and references | HTML | 1 | 4 | Static |
| 165 | Technical Designs | Design Library & Editing | Design Library | Any saved design or Funding diagram, by version | Design renderer | 3 | 3 |  |
| 166 | Technical Designs | Design Library & Editing | Design Editor | Modified design, redrawn | Design renderer | 4 | 3 |  |
| 167 | Technical Designs | Design Library & Editing | Compare Designs | Two designs side by side + comparison rows | Design renderer + HTML table | 4 | 3 | Wide; fixed "Comparisons" folder |
| 168 | Technical Designs | Studios | Market Matrix | Scored matrix, hierarchies computed from scores and named | Matrix renderer, web research, quotes checked | 5 | 3 | Several minutes; not yet seen saved |
| 169 | Technical Designs | Studios | Market Matrix | Scored matrix, hierarchies authored by Claude | Matrix renderer | 5 | 3 |  |
| 170 | Technical Designs | Studios | Infographic Studio | Infographic, illustrated flow layout | 3 calls + web research | 5 | 2 | Same pipeline as the stacked layout |
| 171 | Technical Designs | Studios | Infographic Studio | Infographic, dashboard layout (several panels per slide) | 3 calls + web research | 5 | 2 | Same pipeline as the stacked layout |
| 172 | Technical Designs | Studios | Infographic Studio | Infographic, stacked layout (one section per band or slide) | 3 calls + web research | 5 | 2 (seen) | Sections dropped silently; empty page area |
| 173 | Technical Designs | Studios | Infographic Studio (section type) | Big numbers (with progress bars) (stat_row) | Infographic renderer | 2 | 1 (seen) | Missing from saved file |
| 174 | Technical Designs | Studios | Infographic Studio (section type) | Donut chart (donut) | Infographic renderer | 3 | 3 |  |
| 175 | Technical Designs | Studios | Infographic Studio (section type) | Bar or pencil chart (bar_chart) | Infographic renderer | 3 | 3 |  |
| 176 | Technical Designs | Studios | Infographic Studio (section type) | Ranking bars (ranking) | Infographic renderer | 3 | 3 |  |
| 177 | Technical Designs | Studios | Infographic Studio (section type) | People pictogram (pictogram) | Infographic renderer | 3 | 3 |  |
| 178 | Technical Designs | Studios | Infographic Studio (section type) | Region tile map (region_map) | Infographic renderer | 3 | 3 |  |
| 179 | Technical Designs | Studios | Infographic Studio (section type) | Quote cards (quote_cards) | Infographic renderer | 3 | 3 |  |
| 180 | Technical Designs | Studios | Infographic Studio (section type) | Icon row (icon_row) | Infographic renderer | 2 | 3 |  |
| 181 | Technical Designs | Studios | Infographic Studio (section type) | Steps / timeline (steps) | Infographic renderer | 3 | 3 (seen) | Text spills out of cards |
| 182 | Technical Designs | Studios | Infographic Studio (section type) | Branching tree (pros and cons) (branch_tree) | Infographic renderer | 3 | 3 |  |
| 183 | Technical Designs | Studios | Infographic Studio (section type) | Big callout (callout) | Infographic renderer | 2 | 1 (seen) | Missing from saved file |
| 184 | Technical Designs | Studios | Infographic Studio (section type) | Pipeline / flow diagram (flow) | Infographic renderer | 3 | 3 (seen) | Text spills out of cards |
| 185 | Technical Designs | Studios | Infographic Studio (section type) | Architecture layers (layers) | Infographic renderer | 3 | 3 |  |
| 186 | Technical Designs | Studios | Infographic Studio (section type) | Zones diagram (radial_zones) | Infographic renderer | 3 | 3 |  |
| 187 | Technical Designs | Studios | Infographic Studio (section type) | Requirements table (requirements) | Infographic renderer | 3 | 3 |  |
| 188 | Technical Designs | Studios | Infographic Studio (section type) | Comparison matrix (rating balls) (compare_matrix) | Infographic renderer | 3 | 1 (seen) | Missing from saved file |
| 189 | Technical Designs | Studios | Infographic Studio (section type) | Readiness scale vs threshold (TRL) (readiness) | Infographic renderer | 3 | 3 |  |
| 190 | Technical Designs | Studios | Infographic Studio (section type) | Gauges with targets (gauge_row) | Infographic renderer | 3 | 3 |  |
| 191 | Technical Designs | Studios | Infographic Studio (section type) | Timeline / roadmap (timeline) | Infographic renderer | 3 | 1 (seen) | Missing from saved file |
| 192 | Funding & Projects | Funding: Review | Visualizations | Programmes by category | Plotly bar | 1 | 3 | Default Plotly |
| 193 | Funding & Projects | Funding: Review | Visualizations | Programme cards | HTML | 1 | 3 |  |
| 194 | Funding & Projects | Funding: Review | Visualizations | Funding KPI tiles (programmes, categories, countries, deadlines) | Value boxes | 1 | 3 |  |
| 195 | Funding & Projects | Funding: Review | Visualizations | Funding overview table (saved file) | HTML table | 1 | 3 |  |
| 196 | Funding & Projects | Application: Diagrams | Claude Diagrams | Flowchart as SVG, HTML or Mermaid | Raw code from Claude | 3 | 2 | No style rules; fences break Mermaid |
| 197 | Funding & Projects | Application: Diagrams | Claude Diagrams | Timeline as SVG, HTML or Mermaid | Raw code from Claude | 3 | 2 | No style rules; fences break Mermaid |
| 198 | Funding & Projects | Application: Diagrams | Claude Diagrams | Organisational chart as SVG, HTML or Mermaid | Raw code from Claude | 3 | 2 | No style rules; fences break Mermaid |
| 199 | Funding & Projects | Application: Diagrams | Claude Diagrams | Mind map as SVG, HTML or Mermaid | Raw code from Claude | 3 | 2 | No style rules; fences break Mermaid |
| 200 | Funding & Projects | Application: Diagrams | Claude Diagrams | Architecture as SVG, HTML or Mermaid | Raw code from Claude | 3 | 2 | No style rules; fences break Mermaid |
| 201 | Funding & Projects | Application: Diagrams | Claude Diagrams | Data visualisation as SVG, HTML or Mermaid | Raw code from Claude | 3 | 2 | No style rules; fences break Mermaid |
| 202 | Funding & Projects | Application: Diagrams | Diagram Generator (ChatGPT) | Flowchart as SVG, HTML or Mermaid | Raw code from OpenAI | 3 | 2 | Different vendor and look |
| 203 | Funding & Projects | Application: Diagrams | Diagram Generator (ChatGPT) | Timeline as SVG, HTML or Mermaid | Raw code from OpenAI | 3 | 2 | Different vendor and look |
| 204 | Funding & Projects | Application: Diagrams | Diagram Generator (ChatGPT) | Organisational chart as SVG, HTML or Mermaid | Raw code from OpenAI | 3 | 2 | Different vendor and look |
| 205 | Funding & Projects | Application: Diagrams | Diagram Generator (ChatGPT) | Mind map as SVG, HTML or Mermaid | Raw code from OpenAI | 3 | 2 | Different vendor and look |
| 206 | Funding & Projects | Application: Diagrams | Diagram Generator (ChatGPT) | Network as SVG, HTML or Mermaid | Raw code from OpenAI | 3 | 2 | Different vendor and look |
| 207 | Funding & Projects | Application: Diagrams | Diagram Generator (ChatGPT) | Bar chart as SVG, HTML or Mermaid | Raw code from OpenAI | 3 | 2 | Different vendor and look |