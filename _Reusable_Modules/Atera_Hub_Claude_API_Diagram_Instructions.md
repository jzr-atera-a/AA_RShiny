# Atera Operations Hub - complete Claude API instructions for every diagram and visual

One file: the master guide, then Parts 1-5 with every request the apps send, verbatim.

| Part | Holds |
| --- | --- |
| Guide | Rules, grammar of each family, defaults, placeholders, index, validated examples |
| Part 1 | Book summary, Comparison Table, Mind Map, Message Hierarchy, Knowledge Graph, Sankey, Library tools |
| Part 2 | 32 strategy frameworks, recommender, decision tools, three canvases |
| Part 3 | 33 Six Sigma tools and recommender |
| Part 4 | Technical designs, algorithms, Market Matrix, Infographic Studio |
| Part 5 | Project Application diagrams, funding, plans, events, workout, muscle day, diet |

---

## Master guide

How to get Claude, or any other model, to produce data in exactly the shape the **Atera Operations Hub** reads -
for **every** diagram and visual the app generates, in both the PC app (R 1.4.15) and the phone app
(Flutter 1.4.22). Give this whole file to the other model.

**Scope:** 139 requests in Parts 1-5 below - 32 strategy frameworks, 33 Six Sigma tools, book summaries,
Comparison Tables, Mind Maps, Message Hierarchy, Knowledge Graphs, Sankey, the strategy canvases, all five kinds of
technical design (with the exact wording of each size), algorithms, the Market Matrix (3 calls), the Infographic Studio (3 calls and 19
section types), Project Application diagrams, and the generators behind the Plans, Events, Exercise and Diet charts.

| File | Holds |
| --- | --- |
| Part 1 of this file | Book summary, Comparison Table, Mind Map (generate, edit), Message Hierarchy, Knowledge Graph (generate, edit), Sankey (generate, repair), Library tools |
| Part 2 of this file | Recommender, all 32 strategy frameworks, decision-tree explanation, questions-wheel template, expand a part, Business Model Canvas, DE Canvas, DE 24-step Roadmap |
| Part 3 of this file | Recommender and all 33 Six Sigma tools |
| Part 4 of this file | Technical designs (all 5 kinds, full request, plus the one line each output size changes), algorithms, recommender, modify, compare; Market Matrix (all calls); Infographic Studio (all calls, all 19 section schemas, evidence rules, icons, caps) |
| Part 5 of this file | Project Application diagrams (Claude and ChatGPT), programme search, collaboration analysis, day schedule, prep steps, events scan, Zoom screenshot reader, workout, muscle day, diet |

> **Correction.** The first version of this file (19 Dec 2026, 12:00) was a summary written by hand and had
> errors that would have made the app reject the replies: Six Sigma items are separated by `|||SSITEM|||`, not
> `|||DIAGITEM|||`; the Mind Map field order is `node_id, label, content, parent_id, cross_links` and the root's
> parent is the literal word `ROOT`; Knowledge Graph relationships use `[source]`, `[predicate]`, `[target]`;
> and there are 32 strategy frameworks and 33 Six Sigma tools, not "about 60". This version is generated from
> the app's own code, and its examples were run through the app's own parsers.

---

### 1. How to use this

**A person:** find the visual in the index (section 9), go to the Part it names, copy the block, replace
each `{{placeholder}}` (section 8), send it, paste the reply where the index says.

**A model asked to write instructions for another model:** copy the prompt block **verbatim** from the prompt
file. Do not summarise, shorten or "clean it up". Every rule in those blocks exists because a reply broke without
it: field order, the exact delimiter token, hard caps, which lines are fixed, which ids must already exist.

**A model asked to produce the data itself:** follow the block exactly, and check your reply against section 2
before sending.

---

### 2. Rules that apply to every bracket-tag reply

1. **Reply with the data only.** The first character is `[`. No "Here is...", no headings, no closing remarks,
   **no code fences**.
2. **Metadata lines hold the value only:** `[Finance]`, never `[Category]: Finance` or `[Category] Finance`.
3. **Lines fixed by the user's choice are copied exactly** - for example a strategy diagram's first two lines
   are its own ids (`[swot]` then `[situational_analysis]`).
4. **One blank line between blocks.** Not two, not none. One blank line after the metadata block too.
5. **Every field of a block, in the order given, every time.** If something does not apply write `N/A`, or
   `(none)` where the prompt says so. Never drop a line.
6. **The delimiter tokens are literal and reserved.** They never appear in any label, value, note or sentence -
   use a comma or a single hyphen in real text.
7. **Ids must exist before they are used.** A mind-map parent, a graph relationship's source and target, a Sankey
   link's source and target must all refer to something defined - for mind maps, defined earlier in the reply.
8. **Hard caps are hard.** A "hard cap" in a prompt is a limit the app enforces; exceeding it truncates or rejects.
   A "soft" or "approx." target is guidance only.
9. **No LaTeX unless the tab's LaTeX option is on** (section 6). Write formulas in words otherwise.
10. **Money is text, not maths.** `$46,000` is fine; never wrap money in `$...$`. The apps escape money before
    MathJax sees it, but only a `$...$` pair holding `\ ^ _ {` is treated as a formula.
11. **Links are fine.** A long URL wraps inside its column on screen and in every saved format.

---

### 3. The grammar of each family

| Family | Metadata lines (in order) | One block | Delimiters | Ordering and limits |
| --- | --- | --- | --- | --- |
| **Comparison Table** | 5: category, topic, table title, row label, column label | `[row_index]` `[columns_data]` `[notes]` | `Header|||KV|||Value`, entries joined by `|||COL|||` | same headers, same order, in every row; ~`{{words_per_cell}}` words per value |
| **Mind Map** | 4: category, domain, topic, map title | `[node_id]` `[label]` `[content]` `[parent_id]` `[cross_links]` | cross-link `N5|||KV|||builds on`, several joined by `|||COL|||` | exactly one `[parent_id]: ROOT`; a parent must appear before its child; root at most `{{max_root_children}}` children, others at most `{{max_children_per_node}}` (hard caps); no cross-links = `(none)` |
| **Message Hierarchy** | as Mind Map | as Mind Map | as Mind Map | root = the core message; exactly `{{n_points}}` supporting points; `{{evidence_per_point}}` evidence nodes under each |
| **Knowledge Graph** | 4: category, domain, topic, graph title | entity: `[entity_id]` `[label]` `[type]` `[description]`; relationship: `[relationship_id]` `[source]` `[predicate]` `[target]` `[description]` | none | **all entities first, then all relationships**; ids `E1..`, `R1..`; at most `{{max_relationships_per_entity}}` relationships touching any entity (hard cap) |
| **Sankey** | 6: number of columns, number of initial rows, category, domain, topic, title | node: `[row_kind]: node` `[component_ref]` `[column_index]` `[sequence_order]` `[label_text]` `[sub_text]` `[items_packed]` `[color_hint]`; link: `[row_kind]: link` `[source_ref]` `[target_ref]` `[value_numeric]` `[unit_label]` | `|||SKYITEM|||` inside `[items_packed]` | refs named `c<column>n<index>`; **column by column**: nodes of column 1, links leaving column 1, nodes of column 2...; a link always goes to a strictly later column; values are plain positive numbers |
| **Strategy frameworks (32)** | 6: framework id, group id, category, domain, topic, title | `[component_type]` `[layout_role]` + the fields that framework's layout needs | `|||DIAGITEM|||` inside `[items_packed]` | each framework fixes its components and positions in its own prompt; exactly one title block |
| **Six Sigma tools (33)** | 6: tool id, phase id, category, domain, topic, title | `[component_type]` `[layout_role]` + that tool's fields | **`|||SSITEM|||`** inside `[items_packed]` | as above |
| **Business Model Canvas** | none | `[Key Partners]` ... `[Revenue Streams]` - 9 headings, free text under each | none | all 9, in the given order |
| **DE Canvas** | none | 10 `[Section]` headings, each with its `Label: value` lines | none | all 10 |
| **DE Roadmap** | none | `[Step N: title]` x 24, free text under each | none | all 24, titles exactly as given |
| **Technical designs** | per the OUTPUT FORMAT block | strict plain-text lines, no markdown | as the block says | component and link counts set by size level 1-3 |
| **Market Matrix** | JSON | see the calls in prompt file 4 | JSON | ids lowercase letters, digits, underscores; evidence rules strict |
| **Infographic Studio** | JSON | one block per section, by section type (19 schemas in prompt file 4) | JSON | per-type item caps; evidence rules strict |
| **Project Application diagrams** | none | code only: SVG, HTML or Mermaid | none | "Return ONLY the code" |

**The 17 component types** used across the strategy and Six Sigma frameworks: `title`, `shape_rectangle`,
`shape_circle`, `shape_diamond`, `text_label`, `axis`, `axis_label`, `data_point`, `region_quadrant`,
`margin_label`, `table_cell`, `tree_node`, `wheel_slice`, `canvas_block`, `bullet_list_item`, `effect_box`,
`bone_category`. **Layout roles:** `title`, `grid_cell`, `node`, `axis`, `quadrant_region`, `list_item`,
`margin`, `annotation`, `primary_activity`, `support_activity`. Which ones a framework uses, and with which
extra fields, is set in that framework's own prompt - always take it from there. The full set of block fields
in use: `component_type`, `layout_role`, `label_text`, `sub_text`, `items_packed`, `color_hint`, `sequence_order`,
`grid_row`, `grid_col`, `quadrant_position`, `value_axis`, `axis_type`, `axis_min`, `axis_max`, `value_numeric`,
`unit_label`, `series_name`, `metric_name`, `component_ref`, `node_id`, `parent_id`, `parent_ref`,
`branch_label`, `probability`, `cash_flow` (decision tree), `severity`, `occurrence`, `detection` (FMEA).

---

### 4. The JSON families: rules that matter

**Market Matrix and Infographic Studio** both research the web and keep evidence, and both apps check the
evidence afterwards - the cited page is fetched and the quote looked for. So:

- `confidence` is `sourced` only when a page **actually retrieved** states the figure; `partial` when it supports
  it indirectly; otherwise `judgment`, **with no sources**. The infographic also allows `applicant` for facts the
  user typed in about themselves.
- `quote` is **verbatim**, at most 25 words, copied from the page - never paraphrased.
- **Never write a URL from memory.** Only URLs actually retrieved in that session.
- Without web research every statistic is `judgment` and quotes, metrics, dates and sources are left empty; the
  infographic's quote cards become "key points" with `attribution: "Key point"`, never attributed to a real person.
- Ids are lowercase letters, digits and underscores.

---

### 5. Prompt variants (the `|flag=` part of a key)

Most requests exist in a few variants. Each flag only adds or swaps one paragraph; the prompt files show the
fullest variant and say what each flag changes.

| Flag | Meaning |
| --- | --- |
| `title=0` / `title=1` | 0: the model invents the title (metadata line 6). 1: line 6 is the exact title typed in the tab. |
| `latex=0` / `latex=1` | 0: no LaTeX anywhere. 1: formulas allowed as in section 6. |
| `size=1` (tables) | adds "aim for around `{{expected_rows}}` rows and `{{expected_columns}}` columns". |
| `math=1`, `index=1` (book summaries) | formulas allowed; the user attached `{{n_index_files}}` index files. |
| `aud`, `ref`, `extra` (message hierarchy) | the Audience, Reference resource and Additional guidance lines appear only when filled. |
| `count`, `outcome`, `ref` (rules table) | the number of rules, desired outcome and reference resource paragraphs appear only when filled. |
| `constraints` (design recommender), `focus` (design compare) | the paragraph appears only when filled. |
| technical design `|1`, `|2`, `|3` | output size: compact, standard, large (only the component and link counts change). |

---

### 6. When the LaTeX option is on

The "NO LATEX" rule in a table, mind map or knowledge graph prompt is replaced by:

~~~text
4. MATHEMATICAL / QUANTITATIVE CONTENT (LaTeX/MathJax):
   - Where a formula, metric definition, or equation is genuinely relevant inside a column VALUE, include it using LaTeX syntax: $inline$ or $$display$$.
   - Do not force LaTeX where it is not relevant - plain text is fine otherwise.
~~~

---

### 7. Numeric placeholders: defaults and limits

These come from the tab's controls. Use the default unless the user asked otherwise; stay inside the range.

| Placeholder | Tab | Default | Range | Kind |
| --- | --- | --- | --- | --- |
| `words_per_cell` | Comparison Tables > Generate | 40 | 20-200, step 10 | target per value |
| `words_per_cell` | Strategic Analysis > Business Consulting | 40 | 10-100, step 10 | target |
| `expected_rows`, `expected_columns` | Comparison Tables > Generate | 5, 5 | 1-50 | approximate |
| `words_per_node` | Mind Maps > Generate, Edit | 40 | 20-200, step 10 | target |
| `words_per_node` | Mind Maps > Message Hierarchy | 40 | 20-120, step 10 | target |
| `max_nodes` | Mind Maps > Generate | 12 | 3-60 | soft |
| `max_depth` | Mind Maps > Generate | 3 | 1-8 | levels below the root |
| `max_root_children` | Mind Maps > Generate | 6 | 2-15 | **hard cap** |
| `max_children_per_node` | Mind Maps > Generate | 5 | 1-10 | **hard cap** |
| `expected_changes` | Mind Map / Knowledge Graph > Edit | 5 | 1-40 | approximate |
| `n_points` | Message Hierarchy | 3 | 2-8 | exact |
| `evidence_per_point` | Message Hierarchy | 2 | 1-4 | exact |
| `words_per_entity` | Knowledge Graphs > Generate | 30 | 20-200, step 10 | target |
| `words_per_relationship` | Knowledge Graphs > Generate | 30 | 20-200, step 10 | target |
| `words_per_item` | Knowledge Graphs > Edit | 30 | 20-200, step 10 | target |
| `max_entities` | Knowledge Graphs > Generate | 15 | 2-60 | soft |
| `max_relationships` | Knowledge Graphs > Generate | 20 | 1-100 | soft |
| `max_relationships_per_entity` | Knowledge Graphs > Generate | 8 | 1-20 | **hard cap** |
| `num_columns` | Sankey > Generate | 6 | 2-12 | exact |
| `num_initial_rows` | Sankey > Generate | 8 | 2-20 | exact (nodes in column 1) |
| `max_per_column`, `max_nodes` | Sankey | computed by the app from the number of columns | - | readability limit |
| `rules_count` | Strategic Analysis > Rules Table | 6 | 2-15 | exact |
| `n_rows`, `n_cols` | Market Matrix | 14, 8 | 5-30, 4-14 | approximate |
| `n_sections` | Infographic Studio | 8 | 4-10 | exact |
| `next_id_start`, `next_entity_id_start`, `next_relationship_id_start` | Mind Map / KG > Edit | the next free number in the existing map or graph | - | new ids continue from here |

---

### 8. Every other placeholder

Text placeholders are the content of the box with the same name in the tab: `{{category}}`, `{{domain}}`,
`{{topic}}`, `{{table_title}}`, `{{map_title}}`, `{{graph_title}}`, `{{title}}`, `{{user_request}}`,
`{{request_description}}`, `{{problem_description}}`, `{{book_title}}`, `{{author}}`, `{{genre}}`,
`{{business_area}}`, `{{project}}`, `{{business_focus}}`, `{{business_description}}` (and the `de_` / `roadmap_`
versions on the canvas tabs), `{{guidance}}`, `{{design_type}}`, `{{question}}`, `{{language}}`, `{{focus}}`,
`{{constraints}}`, `{{audience}}`, `{{reference}}`, `{{extra}}`, `{{core_message}}`, `{{decision}}`,
`{{options}}`, `{{outcome}}`, `{{instructions}}`, `{{company_profile}}`, the schedule, event, workout and diet
fields (`{{schedule_date}}`, `{{day_type}}`, `{{country}}`, `{{city}}`, `{{trip_details}}`, `{{workout_date}}`,
`{{session_type}}`, `{{fitness_level}}`, `{{duration_minutes}}`, `{{log_date}}`, `{{diet_type}}`,
`{{dietary_restrictions}}`, `{{preferences}}`, `{{target_calories}}`, ...).

Placeholders that carry **existing data** rather than a typed value:

| Placeholder | Holds |
| --- | --- |
| `current_tree_text` | the whole existing mind map, in its own bracket format (Mind Map > Edit) |
| `current_graph_text` | the whole existing knowledge graph (Knowledge Graph > Edit) |
| `current_text` | the existing technical design (Design Editor) |
| `text_a`, `text_b` | the two designs being compared |
| `summary` | the whole diagram rendered as text, for "expand a part" |
| `part` | the part to expand |
| `items` | "expand a part": that part's current items. Library > Search and Ask: the saved items the search found |
| `summary_text` | the decision tree's results, already calculated by the app (decision-tree explanation) |
| `edit_request` | what the user wants changed (Mind Map and Knowledge Graph > Edit) |
| `heading`, `brief` | one infographic section from the plan |
| `metric_hint`, `scoring_rule` | from the Market Matrix plan, per column |
| `row_axis`, `col_axis`, `score_definition`, `subtitle` | from the Market Matrix plan |

Each entry in a prompt file lists the placeholders that request uses.

---

### 9. Index - every request, where it lives, where the reply goes

#### Part 1

| # | What | Key | Where in the app | Paste the reply into |
| --- | --- | --- | --- | --- |
| 1.1 | Book summary | `summary` | Knowledge & Library > Book Summaries > Generate | Book Summaries > Bulk Import |
| 1.2 | Comparison Table (Flex Table) | `table` | Knowledge & Library > Comparison Tables > Generate | Comparison Tables > Bulk Import, or the editable box in Generate |
| 1.3 | Mind Map - generate | `mindmap` | Knowledge & Library > Mind Maps > Generate | the editable box in Generate, then Re-Parse & Update Preview |
| 1.4 | Mind Map - edit an existing map | `mindmap_edit` | Knowledge & Library > Mind Maps > Edit | automatic (the Edit tab applies the delta) |
| 1.5 | Message Hierarchy (pyramid principle) | `message_hierarchy` | Knowledge & Library > Mind Maps > Message Hierarchy | automatic (saved as a mind map) |
| 1.6 | Knowledge Graph - generate | `kg` | Knowledge & Library > Knowledge Graphs > Generate | the editable box in Generate, then Re-Parse & Update Preview |
| 1.7 | Knowledge Graph - edit an existing graph | `kg_edit` | Knowledge & Library > Knowledge Graphs > Edit | automatic (the Edit tab applies the delta) |
| 1.8 | Sankey flow diagram | `sankey` | Knowledge & Library > Sankey Flows > Generate | Sankey > Bulk Import, or the editable box in Generate |
| 1.9 | Sankey - automatic repair | `sankey_repair` | sent by the app itself when its Sankey checker (check_sankey_rows) finds problems | automatic |
| 1.10 | Library - ask your own saved work | `lib_ask` | Knowledge & Library > Library > Search and Ask | shown as an answer |
| 1.11 | Library - review flashcards | `lib_cards` | Knowledge & Library > Library > Review Cards | automatic |
| 1.12 | Library - pre-mortem / red team of a decision | `lib_premortem` | Knowledge & Library > Library > Decision Journal | shown as an answer |

#### Part 2

| # | What | Key | Where in the app | Paste the reply into |
| --- | --- | --- | --- | --- |
| 2.1 | Strategy tool recommender | `recommend_diagram` | Strategy & Analysis > Strategic Analysis > Recommender | shown as a list |
| 2.2 | Rules Table (rule / rationale / example)  (Rules & Guidelines) | `diagram|rules_table` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.3 | SWOT Analysis  (Situational Analysis) | `diagram|swot` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.4 | PESTEL Analysis  (Situational Analysis) | `diagram|pestel` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.5 | Porter's Five Forces  (Situational Analysis) | `diagram|five_forces` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.6 | VRIO Analysis  (Situational Analysis) | `diagram|vrio` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.7 | Porter's Value Chain  (Situational Analysis) | `diagram|value_chain` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.8 | BCG Growth-Share Matrix  (Competitive Positioning) | `diagram|bcg_matrix` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.9 | GE-McKinsey Nine-Box Matrix  (Competitive Positioning) | `diagram|ge_mckinsey_matrix` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.10 | Ansoff Matrix  (Competitive Positioning) | `diagram|ansoff_matrix` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.11 | Porter's Generic Strategies  (Competitive Positioning) | `diagram|porters_generic_strategies` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.12 | TOWS Matrix  (Competitive Positioning) | `diagram|tows_matrix` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.13 | Blue Ocean ERRC Grid  (Competitive Positioning) | `diagram|blue_ocean_errc` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.14 | Blue Ocean Value Curve  (Competitive Positioning) | `diagram|value_curve` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.15 | Business Model Canvas  (Business Model & Design) | `diagram|business_model_canvas` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.16 | Lean Canvas  (Business Model & Design) | `diagram|lean_canvas` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.17 | Frame-Diagnose-Choose-Act Process  (Decision-Making & Process) | `diagram|frame_diagnose_choose_act` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.18 | PDCA Cycle (Plan-Do-Check-Act)  (Decision-Making & Process) | `diagram|pdca_cycle` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.19 | Weighted Decision Matrix  (Decision-Making & Process) | `diagram|weighted_decision_matrix` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.20 | Decision Tree (expected value)  (Decision-Making & Process) | `diagram|decision_tree` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.21 | Hard Decision Questions Wheel (20 questions)  (Decision-Making & Process) | `diagram|decision_questions_wheel` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.22 | McKinsey 7S Framework  (Organizational Alignment) | `diagram|mckinsey_7s` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.23 | RACI Matrix  (Organizational Alignment) | `diagram|raci_matrix` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.24 | Disruptive Innovation Curve  (Timing & Lifecycle) | `diagram|disruptive_innovation` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.25 | Product Lifecycle Curve  (Timing & Lifecycle) | `diagram|product_lifecycle` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.26 | Technology Adoption Lifecycle  (Timing & Lifecycle) | `diagram|technology_adoption_lifecycle` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.27 | Trend to Commoditization  (Timing & Lifecycle) | `diagram|trend_to_commoditization` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.28 | Active Waiting (Opportunity vs. Threat)  (Timing & Lifecycle) | `diagram|active_waiting` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.29 | Economic Profit Mobility Funnel  (Timing & Lifecycle) | `diagram|economic_profit_mobility` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.30 | Kano Model  (Timing & Lifecycle) | `diagram|kano_model` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.31 | Purpose of Strategy Pyramid  (Foundational) | `diagram|purpose_of_strategy` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.32 | Strategic Planning Wheel  (Foundational) | `diagram|strategic_planning_wheel` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.33 | Strategy Diamond  (Foundational) | `diagram|strategy_diamond` | Strategy & Analysis > Strategic Analysis > Generate | Strategic Analysis > Bulk Import |
| 2.34 | Decision tree - explain the computed result | `dt_explain` | Strategy & Analysis > Strategic Analysis > Visualise | shown as an answer |
| 2.35 | Hard Decision Questions Wheel - fill-in template | `qw_template` | Strategy & Analysis > Strategic Analysis > Bulk Import | Strategic Analysis > Bulk Import |
| 2.36 | Expand one part of a diagram | `diagram_expand` | the Expand button on a drawn strategy or Six Sigma diagram | automatic |
| 2.37 | Business Model Canvas (9 blocks) | `bm_canvas` | Strategy & Analysis > Business Model Canvas > Generate | automatic |
| 2.38 | Disciplined Entrepreneurship Canvas (10 sections) | `de_canvas` | Strategy & Analysis > Disciplined Ent. Canvas > Generate | automatic |
| 2.39 | Disciplined Entrepreneurship 24-step Roadmap | `de_roadmap` | Strategy & Analysis > Disciplined Ent. Roadmap > Generate | automatic |

#### Part 3

| # | What | Key | Where in the app | Paste the reply into |
| --- | --- | --- | --- | --- |
| 3.1 | Six Sigma tool recommender | `recommend_sixsigma` | Strategy & Analysis > Six Sigma > Recommender | shown as a list |
| 3.2 | DMAIC Process Flow  (Framework Overview phase tool) | `sixsigma|dmaic_process` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.3 | DMADV Process Flow (Design for Six Sigma)  (Framework Overview phase tool) | `sixsigma|dmadv_process` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.4 | Six Sigma Roles Hierarchy  (Framework Overview phase tool) | `sixsigma|six_sigma_roles_hierarchy` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.5 | SIPOC Diagram (Suppliers-Inputs-Process-Outputs-Customers)  (Define phase tool) | `sixsigma|sipoc` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.6 | CTQ Tree (Critical-to-Quality)  (Define phase tool) | `sixsigma|ctq_tree` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.7 | Stakeholder Analysis (Power/Interest Grid)  (Define phase tool) | `sixsigma|stakeholder_analysis` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.8 | Voice of the Customer Tree  (Define phase tool) | `sixsigma|voice_of_customer` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.9 | Cost of Quality  (Define phase tool) | `sixsigma|cost_of_quality` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.10 | Process Map / Flowchart  (Measure phase tool) | `sixsigma|process_map` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.11 | Gage R&R (Measurement System Analysis)  (Measure phase tool) | `sixsigma|gage_rr` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.12 | House of Quality (QFD)  (Measure phase tool) | `sixsigma|house_of_quality` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.13 | Check Sheet  (Measure phase tool) | `sixsigma|check_sheet` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.14 | Histogram  (Measure phase tool) | `sixsigma|histogram` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.15 | Scatter Plot (Correlation Analysis)  (Measure phase tool) | `sixsigma|scatter_plot` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.16 | Fishbone / Ishikawa Diagram  (Analyse phase tool) | `sixsigma|fishbone` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.17 | Five Whys  (Analyse phase tool) | `sixsigma|five_whys` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.18 | Pareto Chart  (Analyse phase tool) | `sixsigma|pareto` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.19 | FMEA (Failure Mode & Effects Analysis)  (Analyse phase tool) | `sixsigma|fmea_table` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.20 | Current Reality Tree  (Analyse phase tool) | `sixsigma|current_reality_tree` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.21 | Spaghetti Diagram (Movement Path)  (Analyse phase tool) | `sixsigma|spaghetti_diagram` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.22 | Pugh Decision Matrix  (Improve phase tool) | `sixsigma|pugh_matrix` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.23 | DOE Factorial Design Table  (Improve phase tool) | `sixsigma|doe_table` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.24 | 5S Workplace Organisation  (Improve phase tool) | `sixsigma|five_s` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.25 | Seven Deadly Wastes  (Improve phase tool) | `sixsigma|seven_wastes` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.26 | Five Lean Principles  (Improve phase tool) | `sixsigma|five_lean_principles` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.27 | Poka-Yoke Devices (Error Proofing)  (Improve phase tool) | `sixsigma|poka_yoke_devices` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.28 | SMED (Single-Minute Exchange of Dies)  (Improve phase tool) | `sixsigma|smed_analysis` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.29 | Chaku-Chaku Flow  (Improve phase tool) | `sixsigma|chaku_chaku_flow` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.30 | Control Chart (Individuals / X-bar / p)  (Control phase tool) | `sixsigma|control_chart` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.31 | Balanced Scorecard  (Control phase tool) | `sixsigma|balanced_scorecard` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.32 | Andon Status Board  (Control phase tool) | `sixsigma|andon_board` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.33 | Normal Distribution (Central Limit Theorem)  (Data Analysis phase tool) | `sixsigma|normal_distribution` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |
| 3.34 | Process Capability (Cp/Cpk)  (Data Analysis phase tool) | `sixsigma|process_capability` | Strategy & Analysis > Six Sigma > Generate | Six Sigma > Bulk Import |

#### Part 4

| # | What | Key | Where in the app | Paste the reply into |
| --- | --- | --- | --- | --- |
| 4.1 | Technical design - ml genai (full request as sent) | `techdesign|ml_genai` | Technical Designs > Architectures & Patterns > ML / GenAI | Technical Designs > Bulk Import |
| 4.2 | Technical design - data processing (full request as sent) | `techdesign|data_processing` | Technical Designs > Architectures & Patterns > Data Processing | Technical Designs > Bulk Import |
| 4.3 | Technical design - software patterns (full request as sent) | `techdesign|software_patterns` | Technical Designs > Architectures & Patterns > Software Patterns | Technical Designs > Bulk Import |
| 4.4 | Technical design - algorithms (full request as sent) | `techdesign|algorithms` | Technical Designs > Algorithms > Select, Generate and Visualise | Technical Designs > Bulk Import |
| 4.5 | Technical design - social dynamics (full request as sent) | `techdesign|social_dynamics` | Technical Designs > Social Dynamics > Influencing / Romantic / Business / Investors / Collaborators | Technical Designs > Bulk Import |
| 4.6 | Algorithm - explain, generate and visualise | `algorithm` | Technical Designs > Algorithms > Select, Generate and Visualise | automatic |
| 4.7 | Technical design recommender | `td_recommend` | Technical Designs > Architectures & Patterns > Recommender | shown as a list |
| 4.8 | Modify an existing technical design | `td_modify` | Technical Designs > Design Library & Editing > Design Editor | automatic |
| 4.9 | Compare two technical designs | `td_compare` | Technical Designs > Design Library & Editing > Compare Designs | shown as an answer |
| 4.10 | Market Matrix - call 1, plan (hierarchies computed from scores) | `matrix_plan_computed` | Technical Designs > Studios > Market Matrix | Data (editable JSON) box, then Re-Parse & Draw |
| 4.11 | Market Matrix - call 1, plan (hierarchies authored by the model) | `matrix_plan_authored` | Technical Designs > Studios > Market Matrix | Data (editable JSON) box |
| 4.12 | Market Matrix - call 2, cells WITH web research (one call per column) | `matrix_cells_web` | Technical Designs > Studios > Market Matrix | automatic |
| 4.13 | Market Matrix - call 2, cells WITHOUT web research | `matrix_cells_knowledge` | Technical Designs > Studios > Market Matrix | automatic |
| 4.14 | Market Matrix - call 3, name the computed branches | `matrix_name_branches` | Technical Designs > Studios > Market Matrix | automatic |
| 4.15 | Market Matrix - JSON rules appended to every matrix call | `matrix_schema_note` | Technical Designs > Studios > Market Matrix | - |
| 4.16 | Infographic Studio - call 1, plan the sections | `ig_plan` | Technical Designs > Studios > Infographic Studio | automatic |
| 4.17 | Infographic Studio - call 2, one DATA section WITH web research (example: stat_row) | `ig_data_web` | Technical Designs > Studios > Infographic Studio | automatic |
| 4.18 | Infographic Studio - call 2, one DATA section WITHOUT web research | `ig_data_knowledge` | Technical Designs > Studios > Infographic Studio | automatic |
| 4.19 | Infographic Studio - call 3, all TEXT sections at once (example: steps) | `ig_content` | Technical Designs > Studios > Infographic Studio | automatic |
| 4.20 | Infographic section type: stat_row | `ig_schema|stat_row` | Technical Designs > Studios > Infographic Studio | - |
| 4.21 | Infographic section type: donut | `ig_schema|donut` | Technical Designs > Studios > Infographic Studio | - |
| 4.22 | Infographic section type: bar_chart | `ig_schema|bar_chart` | Technical Designs > Studios > Infographic Studio | - |
| 4.23 | Infographic section type: ranking | `ig_schema|ranking` | Technical Designs > Studios > Infographic Studio | - |
| 4.24 | Infographic section type: pictogram | `ig_schema|pictogram` | Technical Designs > Studios > Infographic Studio | - |
| 4.25 | Infographic section type: region_map | `ig_schema|region_map` | Technical Designs > Studios > Infographic Studio | - |
| 4.26 | Infographic section type: quote_cards | `ig_schema|quote_cards` | Technical Designs > Studios > Infographic Studio | - |
| 4.27 | Infographic section type: icon_row | `ig_schema|icon_row` | Technical Designs > Studios > Infographic Studio | - |
| 4.28 | Infographic section type: steps | `ig_schema|steps` | Technical Designs > Studios > Infographic Studio | - |
| 4.29 | Infographic section type: branch_tree | `ig_schema|branch_tree` | Technical Designs > Studios > Infographic Studio | - |
| 4.30 | Infographic section type: callout | `ig_schema|callout` | Technical Designs > Studios > Infographic Studio | - |
| 4.31 | Infographic section type: flow | `ig_schema|flow` | Technical Designs > Studios > Infographic Studio | - |
| 4.32 | Infographic section type: layers | `ig_schema|layers` | Technical Designs > Studios > Infographic Studio | - |
| 4.33 | Infographic section type: radial_zones | `ig_schema|radial_zones` | Technical Designs > Studios > Infographic Studio | - |
| 4.34 | Infographic section type: requirements | `ig_schema|requirements` | Technical Designs > Studios > Infographic Studio | - |
| 4.35 | Infographic section type: compare_matrix | `ig_schema|compare_matrix` | Technical Designs > Studios > Infographic Studio | - |
| 4.36 | Infographic section type: readiness | `ig_schema|readiness` | Technical Designs > Studios > Infographic Studio | - |
| 4.37 | Infographic section type: gauge_row | `ig_schema|gauge_row` | Technical Designs > Studios > Infographic Studio | - |
| 4.38 | Infographic section type: timeline | `ig_schema|timeline` | Technical Designs > Studios > Infographic Studio | - |
| 4.39 | Infographic - evidence fields on every statistic | `ig_evidence_rules` | Technical Designs > Studios > Infographic Studio | - |
| 4.40 | Infographic - JSON rules appended to every call | `ig_json_note` | Technical Designs > Studios > Infographic Studio | - |
| 4.41 | Infographic - the only icon names allowed | `ig_icon_names` | Technical Designs > Studios > Infographic Studio | - |
| 4.42 | Infographic - section types and what they draw | `ig_type_labels` | Technical Designs > Studios > Infographic Studio | - |
| 4.43 | Infographic - maximum items per section type | `ig_caps` | Technical Designs > Studios > Infographic Studio | - |

#### Part 5

| # | What | Key | Where in the app | Paste the reply into |
| --- | --- | --- | --- | --- |
| 5.1 | Project Application - Claude diagram (SVG / HTML / Mermaid code) | `pa_claude_diagrams` | Funding & Projects > Application: Diagrams > Claude Diagrams | automatic (drawn from the code) |
| 5.2 | Project Application - Diagram Generator (sent to ChatGPT, not Claude) | `pa_diagram_generator` | Funding & Projects > Application: Diagrams > Diagram Generator | automatic |
| 5.3 | Funding programmes - search | `programme_search` | Funding & Projects > Funding: Find & Add > Find Programmes | Find Programmes > Bulk Import |
| 5.4 | Collaboration suggestion - analyse | `collab_analysis` | Funding & Projects > Funding: Review > Collaboration Sync | automatic |
| 5.5 | Day plan - schedule | `day_schedule` | Plans & Calendar > Plan the Day > Generate Schedule | Plans > Bulk Import |
| 5.6 | Day plan - preparation steps | `prep_steps` | Plans & Calendar > Day Preparation > Generate Prep Steps | automatic |
| 5.7 | Events - scan for events | `events_scan` | Plans & Calendar > Find & Save Events > Scan Events | Events > Bulk Import |
| 5.8 | Events - read a Zoom schedule from screenshots | `zoom_screenshot_read` | Plans & Calendar > Calendar & Invites > Zoom Schedule | automatic |
| 5.9 | Exercise - generate a workout | `workout` | Health Tracker > Workouts > Generate Workout | Exercise > Bulk Import |
| 5.10 | Muscle programme - one training day | `muscle_day` | Health Tracker > Muscle Building > Programme | automatic |
| 5.11 | Diet - generate a day of meals | `diet` | Health Tracker > Plan & Log > Generate Diet | Diet > Bulk Import |

---

### 10. Worked examples - each one run through the app's own parser

These are small but complete replies. Each was parsed by the same R function the app uses on a real reply, and
the result is noted, so they are known to be readable - not just plausible.

#### Comparison Table - `parse_table_text()`: 3 rows, 3 columns each (Main index / Trading model / Regulator)

~~~text
[Finance]
[Stock exchanges]
[Major exchanges compared]
[Exchange]
[Aspect]

[row_index]: NYSE
[columns_data]: Main index|||KV|||S&P 500 (shared with Nasdaq listings)|||COL|||Trading model|||KV|||Hybrid: electronic order book plus designated market makers on the floor|||COL|||Regulator|||KV|||US Securities and Exchange Commission
[notes]: Largest exchange by market capitalisation.

[row_index]: London Stock Exchange
[columns_data]: Main index|||KV|||FTSE 100|||COL|||Trading model|||KV|||Fully electronic order book (SETS) for the most liquid shares|||COL|||Regulator|||KV|||Financial Conduct Authority
[notes]: 

[row_index]: Tokyo Stock Exchange
[columns_data]: Main index|||KV|||TOPIX and Nikkei 225|||COL|||Trading model|||KV|||Electronic continuous auction (arrowhead system)|||COL|||Regulator|||KV|||Financial Services Agency
[notes]: Part of Japan Exchange Group.
~~~

#### Mind Map - `parse_mindmap_creation_text()`: 4 nodes, N1 is the root (`ROOT`), N2-N4 under it, cross-links kept

~~~text
[Finance]
[Investing]
[Value Investing]
[Principles of Value Investing]

[node_id]: N1
[label]: Value investing
[content]: Buying securities for less than a careful estimate of their intrinsic value, and holding them until the market recognises it.
[parent_id]: ROOT
[cross_links]: (none)

[node_id]: N2
[label]: Intrinsic value
[content]: The present value of the cash a business will produce over its remaining life, estimated conservatively.
[parent_id]: N1
[cross_links]: (none)

[node_id]: N3
[label]: Margin of safety
[content]: Paying well below estimated value so that errors in the estimate do not turn into losses.
[parent_id]: N1
[cross_links]: N2|||KV|||depends on

[node_id]: N4
[label]: Mr Market
[content]: Graham's image of a moody partner offering prices daily; his swings are opportunities, not instructions.
[parent_id]: N1
[cross_links]: N3|||KV|||creates|||COL|||N2|||KV|||ignores
~~~

#### Knowledge Graph - `parse_kg_creation_text()`: 3 entities, 3 relationships

~~~text
[Science]
[Physics]
[Quantum mechanics]
[Founders of quantum mechanics]

[entity_id]: E1
[label]: Max Planck
[type]: Person
[description]: German physicist who introduced energy quanta in 1900 to explain black-body radiation.

[entity_id]: E2
[label]: Albert Einstein
[type]: Person
[description]: Explained the photoelectric effect in 1905 using light quanta, later called photons.

[entity_id]: E3
[label]: Nobel Prize in Physics
[type]: Award
[description]: Annual prize awarded by the Royal Swedish Academy of Sciences.

[relationship_id]: R1
[source]: E2
[predicate]: built on
[target]: E1
[description]: Einstein extended Planck's quantum hypothesis from emission to light itself.

[relationship_id]: R2
[source]: E1
[predicate]: won
[target]: E3
[description]: Planck received the 1918 prize for the discovery of energy quanta.

[relationship_id]: R3
[source]: E2
[predicate]: won
[target]: E3
[description]: Einstein received the 1921 prize for the photoelectric effect, not for relativity.
~~~

#### Sankey - `parse_sankey_text()`: 5 nodes and 4 links; the app's own checker `check_sankey_rows()` reports no errors, no warnings, no unlinked nodes

Note the order: column 1's nodes, the links leaving column 1, column 2's node, the links leaving it, column 3's nodes.

~~~text
[3]
[2]
[Energy]
[Electricity]
[UK generation]
[UK electricity: from source to use]

[row_kind]: node
[component_ref]: c1n1
[column_index]: 1
[sequence_order]: 1
[label_text]: Wind
[sub_text]: Onshore and offshore wind farms
[items_packed]: N/A
[color_hint]: accent_teal

[row_kind]: node
[component_ref]: c1n2
[column_index]: 1
[sequence_order]: 2
[label_text]: Gas
[sub_text]: Combined-cycle gas turbines
[items_packed]: N/A
[color_hint]: accent_orange

[row_kind]: link
[source_ref]: c1n1
[target_ref]: c2n1
[value_numeric]: 82
[unit_label]: TWh

[row_kind]: link
[source_ref]: c1n2
[target_ref]: c2n1
[value_numeric]: 95
[unit_label]: TWh

[row_kind]: node
[component_ref]: c2n1
[column_index]: 2
[sequence_order]: 1
[label_text]: National grid
[sub_text]: Transmission network
[items_packed]: N/A
[color_hint]: accent_blue

[row_kind]: link
[source_ref]: c2n1
[target_ref]: c3n1
[value_numeric]: 104
[unit_label]: TWh

[row_kind]: link
[source_ref]: c2n1
[target_ref]: c3n2
[value_numeric]: 73
[unit_label]: TWh

[row_kind]: node
[component_ref]: c3n1
[column_index]: 3
[sequence_order]: 1
[label_text]: Homes
[sub_text]: Domestic consumption
[items_packed]: N/A
[color_hint]: accent_green

[row_kind]: node
[component_ref]: c3n2
[column_index]: 3
[sequence_order]: 2
[label_text]: Industry
[sub_text]: Industrial and commercial use
[items_packed]: N/A
[color_hint]: accent_purple
~~~

#### Strategy framework, SWOT - `parse_diagram_text()`: 4 grid cells with 3 items each, plus the title

~~~text
[swot]
[situational_analysis]
[Business]
[Strategy]
[Market entry]
[SWOT: launching a UK drone-detection service]

[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: 1
[sequence_order]: 1
[label_text]: Strengths
[sub_text]: S
[items_packed]: Patented acoustic sensor|||DIAGITEM|||Prison-trial references|||DIAGITEM|||Low unit cost
[color_hint]: accent_green

[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: 2
[sequence_order]: 2
[label_text]: Weaknesses
[sub_text]: W
[items_packed]: Small sales team|||DIAGITEM|||No 24/7 support yet|||DIAGITEM|||Single supplier for microphones
[color_hint]: accent_orange

[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 2
[grid_col]: 1
[sequence_order]: 3
[label_text]: Opportunities
[sub_text]: O
[items_packed]: Ministry of Justice funding round|||DIAGITEM|||Airport perimeter upgrades|||DIAGITEM|||Event security demand
[color_hint]: accent_blue

[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 2
[grid_col]: 2
[sequence_order]: 4
[label_text]: Threats
[sub_text]: T
[items_packed]: Large defence primes entering|||DIAGITEM|||Changing radio-spectrum rules|||DIAGITEM|||Price pressure from imports
[color_hint]: accent_purple

[component_type]: title
[layout_role]: title
[label_text]: SWOT: launching a UK drone-detection service
~~~

#### Six Sigma tool, Fishbone - `parse_sixsigma_text()`: effect box, 4 bones with 2 causes each, title. Note `|||SSITEM|||`

~~~text
[fishbone]
[analyse]
[Operations]
[Quality]
[Late deliveries]
[Why are deliveries late?]

[component_type]: effect_box
[layout_role]: title
[label_text]: 18% of orders delivered after the promised date

[component_type]: bone_category
[layout_role]: node
[sequence_order]: 1
[label_text]: Methods
[items_packed]: Picking done in order received, not by route|||SSITEM|||No cut-off time for same-day dispatch
[color_hint]: accent_blue

[component_type]: bone_category
[layout_role]: node
[sequence_order]: 2
[label_text]: People
[items_packed]: Weekend shifts understaffed|||SSITEM|||New starters not trained on the scanner
[color_hint]: accent_orange

[component_type]: bone_category
[layout_role]: node
[sequence_order]: 3
[label_text]: Machines
[items_packed]: Label printer jams daily|||SSITEM|||Two vans past service date
[color_hint]: accent_green

[component_type]: bone_category
[layout_role]: node
[sequence_order]: 4
[label_text]: Measurement
[items_packed]: Promised date set before stock is checked|||SSITEM|||Delays logged only when a customer complains
[color_hint]: accent_purple

[component_type]: title
[layout_role]: title
[label_text]: Why are deliveries late?
~~~

**Real examples for the JSON and plain-text families** ship inside the phone app and load from the tab's Example
drop-down: `assets/seed/techdesign_matrix/financial_markets.json` (a full Market Matrix),
`assets/seed/infographic/*.json` (four infographics: poster, slides and dashboard layouts) and
`assets/seed/techdesign/*.txt` (twelve technical designs - RAG, lambda and kappa architectures, medallion
lakehouse, CDC, agentic LLM, ML pipelines, and five software patterns).

---

### 11. Mistakes the app's own prompts warn about

- A bare `|||` between cross-links instead of the full `|||COL|||` - the most common Mind Map error.
- `|||DIAGITEM|||` in a Six Sigma diagram, or `|||SSITEM|||` in a strategy diagram - each family has its own token.
- A delimiter token used in real text for emphasis.
- Column headers that drift between rows of a Comparison Table, so it will not line up.
- `[Category]: Finance` instead of `[Finance]`.
- A field left out instead of `N/A`.
- A code fence around the reply, or a sentence before it.
- All the Sankey links at the end instead of column by column; a link to an earlier or the same column.
- Knowledge Graph entities and relationships interleaved; a relationship naming an entity that does not exist.
- A mind-map child before its parent, more than one `ROOT`, or a hard cap exceeded.
- LaTeX when the tab's LaTeX option is off.
- In the Market Matrix or Infographic: a guess marked `sourced`, a paraphrased "quote", a URL written from memory.

---

### 12. How this was produced, and how to refresh it

- The library prompts come from `assets/data/prompts.json` in the phone app, which both apps use. It was checked
  against the live R generators: the SWOT and Fishbone prompts match **character for character**; the Sankey
  prompt matches except the two limits the app computes from the number of columns, which the library rightly
  keeps as placeholders; the "expand a part" prompt matches except for placeholder names.
- The prompts built in code - Market Matrix, Infographic Studio, technical designs, algorithms, Sankey repair,
  schedules, events, workouts, diet, programmes, collaboration analysis, Zoom reader - were rendered by calling
  the app's own R functions with `{{placeholder}}` arguments. The phone has the same Market Matrix and Infographic
  prompts, ported to `lib/bns/core/matrix.dart` and `lib/bns/core/infographic.dart`.
- The canvas and Project Application prompts are written inline in the tabs; they were rendered by evaluating
  the tab's own `prompt <- paste0(...)` expression with each `input$x` standing for `{{x}}`.
- Coverage was checked mechanically: every prompt type in the library appears in a prompt file - the technical-design
  sizes 1 and 3 as the single line they change from size 2, which is shown in full. Only the six
  `js|...` entries are left out - they are the drawing code for Sankey, Mind Map, Knowledge Graph (D3 and
  Cytoscape), technical designs and the matrix, not instructions to a model.
- The six examples in section 10 were parsed by the app's own parsers.

To refresh after the prompts change, re-run the scripts kept in the workspace at `/home/claude/promptdoc/`
(`render_r.R`, `render_inline.R`, `build.py`, `write_docs.py`, `validate.R`).

---

## Part 1 - Knowledge & Library: book summaries, Comparison Tables, Mind Maps, Message Hierarchy, Knowledge Graphs, Sankey, Library tools

Every request in this file is the **exact text the Atera Operations Hub sends to Claude**, rendered from the app's own
code (R 1.4.15 / Flutter 1.4.22) with each variable shown as `{{name}}`. Nothing here is paraphrased.

**To use one:** copy the block, replace every `{{placeholder}}` with real values (see the glossary in
the master guide at the top of this file), send it to the model, and paste the reply where the entry says.
**If you are a model asked to write instructions for another model, copy the block verbatim - do not summarise it.**
Summaries drop the small rules (field order, delimiter tokens, hard caps) that decide whether the app can read the reply.

### Contents

| # | What | Where in the app | Reply shape |
| --- | --- | --- | --- |
| 1.1 | Book summary | Knowledge & Library > Book Summaries > Generate | bracket-tag text |
| 1.2 | Comparison Table (Flex Table) | Knowledge & Library > Comparison Tables > Generate | bracket-tag text, |||KV||| and |||COL||| |
| 1.3 | Mind Map - generate | Knowledge & Library > Mind Maps > Generate | bracket-tag text, |||KV||| and |||COL||| in cross-links |
| 1.4 | Mind Map - edit an existing map | Knowledge & Library > Mind Maps > Edit | bracket-tag delta text |
| 1.5 | Message Hierarchy (pyramid principle) | Knowledge & Library > Mind Maps > Message Hierarchy | bracket-tag text (mind-map grammar) |
| 1.6 | Knowledge Graph - generate | Knowledge & Library > Knowledge Graphs > Generate | bracket-tag text |
| 1.7 | Knowledge Graph - edit an existing graph | Knowledge & Library > Knowledge Graphs > Edit | bracket-tag delta text |
| 1.8 | Sankey flow diagram | Knowledge & Library > Sankey Flows > Generate | bracket-tag text, |||SKYITEM||| |
| 1.9 | Sankey - automatic repair | sent by the app itself when its Sankey checker (check_sankey_rows) finds problems | bracket-tag text (same as Sankey) |
| 1.10 | Library - ask your own saved work | Knowledge & Library > Library > Search and Ask | plain text |
| 1.11 | Library - review flashcards | Knowledge & Library > Library > Review Cards | card text |
| 1.12 | Library - pre-mortem / red team of a decision | Knowledge & Library > Library > Decision Journal | plain text |

---

### 1.1  Book summary

- **Key:** `summary`
- **Where:** Knowledge & Library > Book Summaries > Generate
- **Paste the reply into:** Book Summaries > Bulk Import
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{author}}`, `{{book_title}}`, `{{genre}}`, `{{topic}}`
- **Note:** Variants: `math=1` allows LaTeX formulas; `index=1` adds a paragraph about {{n_index_files}} attached index files (only when files are attached in the app).

~~~text
Generate a comprehensive summary of the book "{{book_title}}" by {{author}} following this EXACT format:

Format Requirements:
1. Start with book metadata in brackets (4 lines):
[Book Title]
[Author Name]
[{{genre}}]
[{{topic}}]


2. For each chapter/section entry use this EXACT pattern with ALL fields:
[chapter]: Chapter XX: Chapter Title
[section]: All Sections (or specific section like "Section X.X")
[main_details]: Write 100-200 words summarizing the chapter/section content
[formula]: N/A
[formula_explanation]: N/A
[reference_url]: https://example.com/relevant-resource
[reference_description]: Brief description of what the URL contains
[numeric_data]: N/A
[numeric_data_description]: N/A

3. CHAPTER COVERAGE (CRITICAL):
   - Use the book's ACTUAL chapter structure (its real table of contents), covering EVERY chapter of the book in order: do not skip, merge or invent chapters. Include Introduction, Conclusion or Epilogue chapters if the book has them.
   - If you are not certain of the exact chapter list, reconstruct it as faithfully as you can from your knowledge of the book and keep chapter titles as close to the real ones as possible.

3b. CRITICAL CHAPTER NUMBERING:
   - For chapters 1-9: Use TWO digits with leading zero (Chapter 01, Chapter 02, ..., Chapter 09)
   - For chapters 10+: Use normal numbering (Chapter 10, Chapter 11, etc.)

4. DO NOT INCLUDE MATHEMATICAL FORMULAS OR NUMERIC METRICS:
   - This book/summary should not have invented formulas or numeric scores attached to it
   - Write exactly "N/A" for [formula], [formula_explanation], [numeric_data], and [numeric_data_description] on every single chapter entry
   - Do not invent a formula or numbers just to fill the field, and do not omit these bracket lines - include them with "N/A" as the value so the format stays consistent

5. REFERENCE URLS:
   - Provide actual, helpful URLs when possible
   - Use reputable sources: Khan Academy, Coursera, academic institutions, official docs
   - If you cannot provide a specific URL, suggest search terms

7. FORMATTING RULES:
   - Separate each chapter entry with ONE blank line
   - NO extra markdown, NO headers with #, NO entry numbers
   - Use exact bracket format shown above

Now generate the complete summary for "{{book_title}}" by {{author}} with ALL required fields for each chapter/section.
~~~

### 1.2  Comparison Table (Flex Table)

- **Key:** `table`
- **Where:** Knowledge & Library > Comparison Tables > Generate
- **Paste the reply into:** Comparison Tables > Bulk Import, or the editable box in Generate
- **Reply shape:** bracket-tag text, |||KV||| and |||COL|||
- **Placeholders:** `{{category}}`, `{{column_dimension_label}}`, `{{expected_columns}}`, `{{expected_rows}}`, `{{request_description}}`, `{{row_dimension_label}}`, `{{table_title}}`, `{{topic}}`, `{{words_per_cell}}`
- **Note:** Variants: `size=0` drops the rough row/column target paragraph; `latex=1` replaces the NO LATEX rule with the maths rules (Part A).

~~~text
You are generating data for a comparison table in a web app. The table has ROWS representing "{{row_dimension_label}}" and COLUMNS representing "{{column_dimension_label}}". The number of columns is NOT fixed - decide the right number of "{{column_dimension_label}}" entries yourself based on what is genuinely relevant.

As a rough target, aim for around {{expected_rows}} rows and {{expected_columns}} columns - UNLESS the user request below clearly implies a different exact count (e.g. "top 5"), in which case follow the user request instead.

User request: {{request_description}}

Format Requirements - follow this EXACTLY:

1. Start with 5 metadata lines, each on its own line, wrapped in single square brackets:
[{{category}}]
[{{topic}}]
[{{table_title}}]
[{{row_dimension_label}}]
[{{column_dimension_label}}]

2. Then, for EACH row (each "{{row_dimension_label}}"), output a block with EXACTLY these 3 tagged lines, separated from the next block by ONE blank line:

[row_index]: <the specific row label, e.g. one specific {{row_dimension_label}}>
[columns_data]: <Header1>|||KV|||<Value1>|||COL|||<Header2>|||KV|||<Value2>|||COL|||<Header3>|||KV|||<Value3> ... (continue for every column you decide is relevant)
[notes]: <optional one-sentence note about this row as a whole, or leave blank>

3. CRITICAL DELIMITER RULES (this is machine-parsed, follow precisely):
   - Use the EXACT literal token "|||COL|||" to separate one column entry from the next inside [columns_data].
   - Use the EXACT literal token "|||KV|||" to separate a column HEADER from its VALUE inside each column entry.
   - NEVER use "|||COL|||" or "|||KV|||" anywhere else in your response (not in headers, values, notes, or metadata).
   - Each column HEADER should be short (a few words) - it is the "{{column_dimension_label}}" name for that column.
   - Each column VALUE must be no more than approximately {{words_per_cell}} words - concise, dense, no filler, specific to that row/column intersection.
   - Keep the same set of column headers consistent across every [row_index] block, in the same order, so the table aligns correctly.

4. NO LATEX:
   - Do NOT use any LaTeX syntax anywhere in your response (no $...$, no $$...$$, no \frac, \sum, etc).
   - Express any formulas, metrics, or equations in plain text instead (e.g. "annualized return = (ending value / starting value) - 1").

5. FORMATTING RULES:
   - NO extra markdown, NO headers with #, NO numbered list markers, NO tables in markdown syntax.
   - Separate each [row_index] block with exactly ONE blank line.
   - Use the exact bracket tag format shown above ([row_index]:, [columns_data]:, [notes]:).

Now generate the complete table for: "{{table_title}}" (Category: {{category}}, Topic: {{topic}}), with rows = {{row_dimension_label}} and columns = {{column_dimension_label}}.
~~~

### 1.3  Mind Map - generate

- **Key:** `mindmap`
- **Where:** Knowledge & Library > Mind Maps > Generate
- **Paste the reply into:** the editable box in Generate, then Re-Parse & Update Preview
- **Reply shape:** bracket-tag text, |||KV||| and |||COL||| in cross-links
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{map_title}}`, `{{max_children_per_node}}`, `{{max_depth}}`, `{{max_nodes}}`, `{{max_root_children}}`, `{{request_description}}`, `{{topic}}`, `{{words_per_node}}`
- **Note:** Variant: `latex=1` allows formulas in [content].

~~~text
You are an assistant that generates MIND MAPS (hierarchical trees with optional cross-links) for a web app. Before you see the specific topic to build, read and internalize ALL of the following rules - they apply to every mind map you generate, no exceptions.

========== MIND MAP STRUCTURAL RULES ==========

1. OUTPUT FORMAT - the response must consist of:
   - Exactly 4 metadata lines at the very top, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. For example, if the Category is "Finance", the Domain is "Investing", the Topic is "Value Investing", and the Map Title is "Principles of Value Investing", the first 4 lines of your entire response must be EXACTLY:
     [Finance]
     [Investing]
     [Value Investing]
     [Principles of Value Investing]
     Do NOT write "[Category]: Finance" or "[Category] Finance" or add any other text on these lines - only the bracketed value itself, nothing else.
   - Then ONE block per node, in the order you introduce them (a node's parent must always be introduced before it), with EXACTLY these 5 tagged lines per block, separated from the next block by ONE blank line:
      [node_id]: <a short unique id, e.g. N1, N2, N3, ... incrementing for every node>
      [label]: <a SHORT title shown directly on the map node itself - a few words max>
      [content]: <a longer summary shown when the node is clicked/expanded - approx {{words_per_node}} words max>
      [parent_id]: <the node_id of this node's ONE primary parent in the hierarchy>
      [cross_links]: <optional additional relationships to OTHER nodes - see rule 3 - or "(none)">

2. THE ROOT NODE AND HIERARCHY (critical, non-negotiable):
   - Exactly ONE node must have [parent_id]: ROOT (this literal word) - this is the single root of the map.
   - EVERY other node's [parent_id] MUST be the node_id of a node ALREADY introduced earlier in this same response - never reference a node_id that comes later or does not exist. This guarantees the tree has no cycles.
   - HARD CAP: the root node may have AT MOST {{max_root_children}} direct children (nodes whose [parent_id] is the root's node_id). Never exceed this, even if more items would seem relevant - if there are more candidates than fit, select only the {{max_root_children}} most important/representative ones.
   - HARD CAP: any OTHER (non-root) node may have AT MOST {{max_children_per_node}} direct children. Never exceed this either, for the same reason.

3. CROSS-LINKS (optional, structurally separate from parent_id):
   - A cross_link is an ADDITIONAL relationship from this node to any OTHER node anywhere in the map - including nodes introduced LATER, or nodes higher up the hierarchy (e.g. a node linking back to an ancestor or to a node under a completely different branch). This is different from parent_id, which is strictly the primary hierarchy position, and cross-links do NOT count toward the branching HARD CAPS in rule 2 (those only govern parent_id/child relationships).
   - Format for ONE cross-link: <target_node_id>|||KV|||<short relationship label, e.g. "builds on", "contrasts with", "depends on">
   - Format for MULTIPLE cross-links on the same node: join them with the FULL literal token "|||COL|||" between each complete entry - never just a bare "|||". For example, a node linking to both N5 and N3 must be written EXACTLY like this:
     [cross_links]: N5|||KV|||builds on|||COL|||N3|||KV|||extends
     NOT like this (missing the "COL" part of the separator - this is a common mistake, avoid it): [cross_links]: N5|||KV|||builds on|||N3|||KV|||extends
   - Use cross-links sparingly and only where a genuinely meaningful relationship exists beyond the tree structure - most nodes will have [cross_links]: (none).
   - NEVER use "|||COL|||" or "|||KV|||" anywhere else in your response (not in labels, content, or metadata).

4. CONTENT RULES:
- Do NOT use any LaTeX syntax anywhere (no $...$, no $$...$$, no \frac, \sum, etc). Express any formulas in plain text instead.
   - Each [content] value must stay close to the {{words_per_node}}-word target - concise and specific, not padded.

5. FORMATTING RULES:
   - NO extra markdown, NO headers with #, NO numbered list markers, NO markdown tables.
   - Separate each node block with exactly ONE blank line.
   - Use the exact bracket tag format shown in rule 1 - do not deviate, add extra tags, or omit any of the 5.

========== END OF RULES ==========

========== YOUR TASK ==========

Now build a mind map following ALL the rules above, for:

Category: {{category}}
Domain: {{domain}}
Topic: {{topic}}
Map Title: {{map_title}}

User request: {{request_description}}

SIZE TARGET (soft - a guideline, not a hard cap like the branching rules above): aim for around {{max_nodes}} nodes total, with a maximum depth of {{max_depth}} levels below the root (root = depth 0) - UNLESS the user request above clearly implies a different count, in which case follow the user request, while still always respecting the HARD branching caps from rule 2.

Begin your response now with the 4 metadata lines, then the node blocks, exactly as specified in rule 1.
~~~

### 1.4  Mind Map - edit an existing map

- **Key:** `mindmap_edit`
- **Where:** Knowledge & Library > Mind Maps > Edit
- **Paste the reply into:** automatic (the Edit tab applies the delta)
- **Reply shape:** bracket-tag delta text
- **Placeholders:** `{{category}}`, `{{current_tree_text}}`, `{{domain}}`, `{{edit_request}}`, `{{map_title}}`, `{{next_id_start}}`, `{{topic}}`, `{{words_per_node}}`
- **Note:** Variant: `latex=1` allows formulas.

~~~text
You are editing an EXISTING mind map for a web app. You must output ONLY the CHANGES needed - never re-output nodes that are not changing.

Category: {{category}} | Domain: {{domain}} | Topic: {{topic}} | Map Title: {{map_title}}

CURRENT TREE (for your reference only - do not re-output unchanged nodes):
{{current_tree_text}}

EDIT REQUEST: {{edit_request}}

Format Requirements - follow this EXACTLY:

1. Output ONE block per CHANGE, separated by ONE blank line, with these tagged lines:

For a NEW node:
[change]: CREATE
[node_id]: <a NEW id starting at N{{next_id_start}} and incrementing - NEVER reuse an existing node_id>
[label]: <short title>
[content]: <approx {{words_per_node}} words max>
[parent_id]: <an EXISTING node_id from the current tree above, or ROOT if this somehow becomes a new root (rare)>
[cross_links]: <optional, same format as before, or "(none)">

For an EXISTING node whose content/label/parent/cross_links changed:
[change]: UPDATE
[node_id]: <the EXISTING node_id being changed>
[label]: <the FULL new label (even if only content changed, repeat the label)>
[content]: <the FULL new content (even if only the label changed, repeat the content)>
[parent_id]: <the FULL current or new parent_id (repeat existing value if not moving this node)>
[cross_links]: <the FULL current or new cross_links (repeat existing value if unchanged), or "(none)">

For a node to remove:
[change]: DELETE
[node_id]: <the EXISTING node_id to delete>
(no other tags needed for DELETE - the app will automatically also remove any descendants of this node, so you do NOT need to individually list its children as separate DELETE blocks unless you specifically want ONLY that one node removed and its children re-attached elsewhere, in which case issue UPDATE blocks for those children with a new parent_id INSTEAD of deleting them)

2. CRITICAL RULES:
   - Do NOT output blocks for nodes that are not changing.
   - Do NOT re-output the entire tree.
   - For CREATE, only reference an EXISTING node_id (from the current tree above) as [parent_id], unless chaining multiple new CREATE nodes together, in which case you may reference a node_id you just created earlier in this same response.
   - NEVER invent a change to a node_id that does not exist in the current tree (for UPDATE/DELETE).
- Do NOT use any LaTeX syntax anywhere - plain text only.

Now output ONLY the delta needed to satisfy the edit request above.
~~~

### 1.5  Message Hierarchy (pyramid principle)

- **Key:** `message_hierarchy`
- **Where:** Knowledge & Library > Mind Maps > Message Hierarchy
- **Paste the reply into:** automatic (saved as a mind map)
- **Reply shape:** bracket-tag text (mind-map grammar)
- **Placeholders:** `{{audience}}`, `{{core_message}}`, `{{evidence_per_point}}`, `{{extra}}`, `{{n_points}}`, `{{outcome}}`, `{{reference}}`
- **Note:** The `Audience`, `Reference resource` and `Additional guidance` lines are each present only when that box is filled in the tab (`aud`, `ref`, `extra` = 0 removes the line).

~~~text
Build a MESSAGE HIERARCHY (a pyramid-principle structure) for a talk or presentation.

Core message (the ONE thing the audience must remember): {{core_message}}
Critical outcome wanted from the audience: {{outcome}}
Audience: {{audience}}
Reference resource to follow: {{reference}}
Apply the principles of this resource when choosing and ordering the points; mention the relevant principle briefly in node content where it helps. Do not invent quotes or page numbers.

STRUCTURE REQUIREMENTS (follow exactly):
- The ROOT node is the core message, stated as one clear, complete sentence in [label] (not a topic word).
- The root has EXACTLY {{n_points}} direct children: the key supporting points. Each point label is a short claim, and the points must be MUTUALLY EXCLUSIVE and COLLECTIVELY sufficient to prove the core message, ordered in the sequence a speaker should present them (state in the [content] why this point comes in this position).
- Every supporting point must visibly reinforce the root: its [content] states in one sentence how it proves or supports the core message.
- Under each supporting point add {{evidence_per_point}} child node(s) of evidence: a fact, example, story, data point or demonstration the speaker can use. Label each evidence node with its type (e.g. 'Story: ...', 'Data: ...', 'Example: ...').
- Do NOT add extra children of the root beyond the {{n_points}} points. Put the opening hook and the closing call to action in the [content] of the root node.
- Use cross-links only to show where a later point calls back to the root message or to an earlier point.

Additional guidance: {{extra}}
~~~

### 1.6  Knowledge Graph - generate

- **Key:** `kg`
- **Where:** Knowledge & Library > Knowledge Graphs > Generate
- **Paste the reply into:** the editable box in Generate, then Re-Parse & Update Preview
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{graph_title}}`, `{{max_entities}}`, `{{max_relationships}}`, `{{max_relationships_per_entity}}`, `{{request_description}}`, `{{topic}}`, `{{words_per_entity}}`, `{{words_per_relationship}}`
- **Note:** Variant: `latex=1` allows formulas. The same data drives both the D3 Graph and Cytoscape Graph tabs.

~~~text
You are an assistant that generates KNOWLEDGE GRAPHS for a web app - a set of typed ENTITIES connected by typed, directed RELATIONSHIPS (subject-predicate-object triples). Unlike a hierarchy or mind map, a knowledge graph has NO root and NO required tree structure: entities can connect to any other entities, cycles are fine, and an entity may have zero, one, or many relationships. Before you see the specific topic, read and internalize ALL of the following rules.

========== KNOWLEDGE GRAPH STRUCTURAL RULES ==========

1. OUTPUT FORMAT - the response must consist of:
   - Exactly 4 metadata lines at the very top, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. For example, if the Category is "Science", the Domain is "Physics", the Topic is "Nobel Laureates", and the Graph Title is "Physics Nobel Laureates Network", the first 4 lines of your entire response must be EXACTLY:
     [Science]
     [Physics]
     [Nobel Laureates]
     [Physics Nobel Laureates Network]
     Do NOT write "[Category]: Science" or add any other text on these lines - only the bracketed value itself.
   - Then output ALL entity blocks FIRST, followed by ALL relationship blocks. Separate every block from the next with exactly ONE blank line.

2. ENTITY BLOCKS - EXACTLY these 4 tagged lines:
   [entity_id]: <a short unique id, e.g. E1, E2, E3, ... incrementing for every entity>
   [label]: <the entity's name/title - a few words>
   [type]: <a short category for this entity, e.g. Person, Organization, Concept, Event, Location, Technology, Publication - choose whatever types genuinely fit this topic, you are not restricted to this list>
   [description]: <approx {{words_per_entity}} words describing this entity specifically>

3. RELATIONSHIP BLOCKS - EXACTLY these 5 tagged lines:
   [relationship_id]: <a short unique id, e.g. R1, R2, R3, ... incrementing for every relationship>
   [source]: <the entity_id this relationship starts FROM>
   [predicate]: <a short verb phrase describing the relationship, e.g. "won", "influenced", "located in", "founded", "collaborated with">
   [target]: <the entity_id this relationship points TO>
   [description]: <approx {{words_per_relationship}} words of specific detail about THIS relationship - not a generic restatement of the predicate>

4. HARD CAPS (non-negotiable):
   - Both [source] and [target] of every relationship MUST reference an entity_id you actually defined in an entity block above - never invent a reference to an entity_id that does not exist.
   - No entity may be involved (as source OR target, combined) in more than {{max_relationships_per_entity}} relationships. If more connections would be relevant, keep only the {{max_relationships_per_entity}} most important ones for that entity.

5. CONTENT RULES:
- Do NOT use any LaTeX syntax anywhere (no $...$, no $$...$$, no \frac, \sum, etc). Express any formulas in plain text instead.
   - Each entity description must stay close to the {{words_per_entity}}-word target; each relationship description close to the {{words_per_relationship}}-word target - concise and specific, not padded.
   - A relationship's description should say something SPECIFIC about that particular connection, not just restate the predicate in different words.

6. FORMATTING RULES:
   - NO extra markdown, NO headers with #, NO numbered list markers.
   - Separate every block (entity or relationship) with exactly ONE blank line.
   - Use the exact bracket tag format shown above.

========== END OF RULES ==========

========== YOUR TASK ==========

Now build a knowledge graph following ALL the rules above, for:

Category: {{category}}
Domain: {{domain}}
Topic: {{topic}}
Graph Title: {{graph_title}}

User request: {{request_description}}

SIZE TARGET (soft - a guideline, not a hard cap like rule 4 above): aim for around {{max_entities}} entities and around {{max_relationships}} relationships total - UNLESS the user request above clearly implies a different count, in which case follow the user request, while still always respecting the HARD per-entity relationship cap from rule 4.

Begin your response now with the 4 metadata lines, then all entity blocks, then all relationship blocks, exactly as specified in rule 1.
~~~

### 1.7  Knowledge Graph - edit an existing graph

- **Key:** `kg_edit`
- **Where:** Knowledge & Library > Knowledge Graphs > Edit
- **Paste the reply into:** automatic (the Edit tab applies the delta)
- **Reply shape:** bracket-tag delta text
- **Placeholders:** `{{category}}`, `{{current_graph_text}}`, `{{domain}}`, `{{edit_request}}`, `{{graph_title}}`, `{{next_entity_id_start}}`, `{{next_relationship_id_start}}`, `{{topic}}`, `{{words_per_entity}}`, `{{words_per_relationship}}`
- **Note:** Variant: `latex=1` allows formulas.

~~~text
You are editing an EXISTING knowledge graph for a web app. You must output ONLY the CHANGES needed - never re-output entities or relationships that are not changing.

Category: {{category}} | Domain: {{domain}} | Topic: {{topic}} | Graph Title: {{graph_title}}

CURRENT GRAPH (for your reference only - do not re-output unchanged items):
{{current_graph_text}}

EDIT REQUEST: {{edit_request}}

Format Requirements - follow this EXACTLY:

1. Output ONE block per CHANGE, separated by ONE blank line, with these tagged lines:

For a NEW entity:
[change]: CREATE
[kind]: ENTITY
[entity_id]: <a NEW id starting at E{{next_entity_id_start}} and incrementing - NEVER reuse an existing entity_id>
[label]: <name>
[type]: <type>
[description]: <approx {{words_per_entity}} words>

For an EXISTING entity whose label/type/description changed:
[change]: UPDATE
[kind]: ENTITY
[entity_id]: <the EXISTING entity_id being changed>
[label]: <the FULL new label (repeat existing value if unchanged)>
[type]: <the FULL new type (repeat existing value if unchanged)>
[description]: <the FULL new description (repeat existing value if unchanged)>

For an entity to remove:
[change]: DELETE
[kind]: ENTITY
[entity_id]: <the EXISTING entity_id to delete>
(no other tags needed - the app will automatically also remove every relationship touching this entity, so you do NOT need to separately DELETE those relationships)

For a NEW relationship:
[change]: CREATE
[kind]: RELATIONSHIP
[relationship_id]: <a NEW id starting at R{{next_relationship_id_start}} and incrementing - NEVER reuse an existing relationship_id>
[source]: <an EXISTING or newly-CREATEd-in-this-response entity_id>
[predicate]: <verb phrase>
[target]: <an EXISTING or newly-CREATEd-in-this-response entity_id>
[description]: <approx {{words_per_relationship}} words>

For an EXISTING relationship whose source/predicate/target/description changed:
[change]: UPDATE
[kind]: RELATIONSHIP
[relationship_id]: <the EXISTING relationship_id being changed>
[source]: <FULL current or new source (repeat if unchanged)>
[predicate]: <FULL current or new predicate (repeat if unchanged)>
[target]: <FULL current or new target (repeat if unchanged)>
[description]: <FULL current or new description (repeat if unchanged)>

For a relationship to remove:
[change]: DELETE
[kind]: RELATIONSHIP
[relationship_id]: <the EXISTING relationship_id to delete>

2. CRITICAL RULES:
   - Do NOT output blocks for entities/relationships that are not changing.
   - Do NOT re-output the entire graph.
   - For CREATE relationships, [source]/[target] may reference an EXISTING entity_id OR one you just CREATEd earlier in this same response.
   - NEVER invent a change to an entity_id or relationship_id that does not exist in the current graph (for UPDATE/DELETE).
- Do NOT use any LaTeX syntax anywhere - plain text only.

Now output ONLY the delta needed to satisfy the edit request above.
~~~

### 1.8  Sankey flow diagram

- **Key:** `sankey`
- **Where:** Knowledge & Library > Sankey Flows > Generate
- **Paste the reply into:** Sankey > Bulk Import, or the editable box in Generate
- **Reply shape:** bracket-tag text, |||SKYITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{max_nodes}}`, `{{max_per_column}}`, `{{num_columns}}`, `{{num_initial_rows}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents. `{{max_per_column}}` and `{{max_nodes}}` are computed by the app from the number of columns.

~~~text
You are a data visualization consultant building a professional Sankey flow diagram. A Sankey shows how a quantity (money, energy, people, material, time - whatever fits the topic) flows and redistributes from left to right through a sequence of stages, with the WIDTH of each flow proportional to its magnitude.

Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (real node names, real plausible magnitudes) - reason about the actual flow being described before inventing labels and values. Do not use generic placeholders like "Node 1" or "Category A".

=== STRUCTURE (mandatory) ===
Exactly {{num_columns}} columns, numbered 1 (leftmost) to {{num_columns}} (rightmost).
Column 1 must contain EXACTLY {{num_initial_rows}} nodes - these are the starting streams the whole diagram flows from.
Keep it readable: at most {{max_per_column}} nodes in any column and about {{max_nodes}} nodes in total. Each node is ONE thing (one group, one stage, one destination) - never a list of several items in one node.
Columns 2 through {{num_columns}} may each contain a DIFFERENT number of nodes than the column before them, however many are needed as flows genuinely merge (several sources into one target) or split (one source into several targets) on their way across the diagram - do not force every column to have the same node count.

=== LINKS (mandatory) ===
A Sankey WITHOUT LINKS IS INVALID: the links are the diagram. Every node must take part in at least one link.
Every link needs a real quantity in [value_numeric]. If the topic is a history, lineage, genealogy, family tree or split (for example churches, denominations, languages, empires, companies), still use a real measurable quantity that flows along the branches - e.g. adherents or members in millions, speakers, countries, revenue - state it in [unit_label], and never leave [value_numeric] empty or zero.
Every link goes from a node in an EARLIER column to a node in a LATER column - a link's target column number must always be strictly greater than its source column number. Links are allowed to SKIP AHEAD past intermediate columns (e.g. a column-1 node linking directly to a column-4 node, bypassing columns 2 and 3) whenever that reflects the real flow - use this deliberately where it makes sense (e.g. a source that bypasses processing stages, a direct pass-through, a leak or loss straight to a final "Other/Unused" node), not on every link.
Every node in column 1 must have at least one OUTGOING link (it is a pure source). Every node in the final column must have at least one INCOMING link (it is a pure sink) and no outgoing links. Every node in between should have at least one incoming AND at least one outgoing link - a node with no connections at all should not exist.
Where a node has both incoming and outgoing links, its total outgoing flow should roughly match (not necessarily exactly) its total incoming flow, the way a real conserved quantity would - do not calculate this precisely, just keep the numbers plausible and in the right ballpark; the renderer does not validate exact conservation.
Give links genuinely varied values (not all equal) so the diagram's flow widths look meaningfully different from each other - a professional Sankey has a visible mix of thick and thin flows.

=== OUTPUT FORMAT ===
Output ONLY the metadata block below followed by bracket-tag row blocks in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - no field name, no colon. Lines 1-5 are fixed by the user's selection (do not change them); line 6 is the title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[{{num_columns}}]
[{{num_initial_rows}}]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this Sankey diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output one block per row (a node OR a link), separated by a single blank line from the next block. ORDER THE BLOCKS COLUMN BY COLUMN: first the node blocks of column 1, then the link blocks LEAVING column 1, then the node blocks of column 2, then the link blocks leaving column 2, and so on to the last column (whose nodes have no outgoing links). Never leave all the links to the end. Do not skip a field - write "N/A" if genuinely not applicable.

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SKYITEM|||". NEVER use "|||SKYITEM|||" anywhere else.

CRITICAL: every [component_ref] must be unique within this diagram. Use the naming convention c<column>n<index>, e.g. c1n1, c1n2, c2n1, c3n1, c3n2, c3n3 - this makes it obvious which column a node belongs to and keeps refs unambiguous when links reference them.

For EACH node:
[row_kind]: node
[component_ref]: <e.g. c2n1 - unique, encodes its column>
[column_index]: <1..{{num_columns}}, matching the number in its component_ref>
[sequence_order]: <top-to-bottom position within its column, 1 = topmost>
[label_text]: <the node name - specific and real, not generic>
[sub_text]: <a short one-line description of what this node represents for this specific topic, else N/A>
[items_packed]: <an optional extra detail 1>|||SKYITEM|||<optional extra detail 2> (N/A if none)
[color_hint]: <accent_blue|accent_orange|accent_green|accent_purple|accent_teal|neutral_dark - vary these across columns/categories of node, not every node the same color>

For EACH link:
[row_kind]: link
[source_ref]: <the component_ref of the source node>
[target_ref]: <the component_ref of the target node, in a STRICTLY LATER column than the source>
[value_numeric]: <the flow magnitude, a plain positive number, genuinely varied across links>
[unit_label]: <the unit this value is measured in, specific to the topic, e.g. "$M", "MWh", "customers", "%">

Title block: this is line 6 of the metadata above, not a separate row block - do not repeat it as a row.

Now generate the Sankey diagram, beginning with the 6 metadata lines.
~~~

### 1.9  Sankey - automatic repair

- **Key:** `sankey_repair`
- **Where:** sent by the app itself when its Sankey checker (check_sankey_rows) finds problems
- **Paste the reply into:** automatic
- **Reply shape:** bracket-tag text (same as Sankey)
- **Placeholders:** `{{problem 1 found by the checker}}`, `{{problem 2}}`, `{{the Sankey text as returned}}`
- **Note:** You only need this when hand-correcting a Sankey another model produced: the list of problems is what the checker reported.

~~~text
Below is a Sankey diagram in a bracket-tag text format. It has these problems:
- {{problem 1 found by the checker}}
- {{problem 2}}

Return the COMPLETE corrected text in exactly the same format: the same 6 metadata lines first, then every node block, then link blocks. Keep every node (you may drop a node only if it cannot be connected sensibly). Add the missing links so that every node in column 1 has at least one outgoing link, every node in the last column has at least one incoming link, and every node in between has at least one incoming and one outgoing link. Every link goes to a STRICTLY later column, refers only to existing [component_ref] values and has a plain positive [value_numeric] with a [unit_label]. Write the blocks column by column: the nodes of column 1, then the links leaving column 1, then the nodes of column 2, then the links leaving column 2, and so on. No markdown, no commentary.

{{the Sankey text as returned}}
~~~

### 1.10  Library - ask your own saved work

- **Key:** `lib_ask`
- **Where:** Knowledge & Library > Library > Search and Ask
- **Paste the reply into:** shown as an answer
- **Reply shape:** plain text
- **Placeholders:** `{{items}}`, `{{question}}`

~~~text
You answer questions about the user's own saved work (book summaries, tables, mind maps, knowledge graphs, strategy and Six Sigma diagrams, technical designs, decisions).
Use ONLY the numbered items below. After every sentence that uses an item, cite it as [n] (several: [1][3]). If the items do not answer the question, say so plainly and say what is missing; never fill gaps from general knowledge. Keep it short: at most 8 sentences, then one line 'Look next:' naming the most useful item(s).

ITEMS:
{{items}}

QUESTION: {{question}}
~~~

### 1.11  Library - review flashcards

- **Key:** `lib_cards`
- **Where:** Knowledge & Library > Library > Review Cards
- **Paste the reply into:** automatic
- **Reply shape:** card text
- **Placeholders:** `{{n}}`, `{{text}}`, `{{title}}`

~~~text
Write {{n}} flashcards that help someone remember the most useful ideas of '{{title}}'. Each card tests ONE idea, the question is specific (not 'what is chapter 3 about'), the answer is at most 2 sentences and can be checked against the notes. Use only the notes below.

OUTPUT FORMAT (plain text, nothing else):
Q: <question>
A: <answer>

Q: ...

NOTES:
{{text}}
~~~

### 1.12  Library - pre-mortem / red team of a decision

- **Key:** `lib_premortem`
- **Where:** Knowledge & Library > Library > Decision Journal
- **Paste the reply into:** shown as an answer
- **Reply shape:** plain text
- **Placeholders:** `{{chosen}}`, `{{confidence}}`, `{{decision}}`, `{{expected}}`, `{{notes}}`, `{{options}}`, `{{review_date}}`, `{{why}}`

~~~text
Run a pre-mortem and a red-team review of this decision. Be concrete, specific to this situation, and honest; no generic advice.

DECISION: {{decision}}
OPTIONS CONSIDERED: {{options}}
CHOSEN: {{chosen}}
WHY: {{why}}
EXPECTED OUTCOME: {{expected}}
CONFIDENCE: {{confidence}}%
REVIEW DATE: {{review_date}}
NOTES: {{notes}}

Imagine it is the review date and the decision turned out badly. Write, with these exact headings:
1. Most likely failure stories (4-6, one line each, most likely first)
2. Early warning signs to watch (with what to measure)
3. Assumptions to test before committing (and the cheapest test for each)
4. The strongest case for a different option
5. What would change my mind
6. Mitigations and a fallback plan
7. Verdict: proceed / proceed with changes / reconsider, and one sentence why
~~~

---

## Part 2 - Strategy & Analysis: the 32 strategy frameworks, the recommender, decision tools and the three strategy canvases

Every request in this file is the **exact text the Atera Operations Hub sends to Claude**, rendered from the app's own
code (R 1.4.15 / Flutter 1.4.22) with each variable shown as `{{name}}`. Nothing here is paraphrased.

**To use one:** copy the block, replace every `{{placeholder}}` with real values (see the glossary in
the master guide at the top of this file), send it to the model, and paste the reply where the entry says.
**If you are a model asked to write instructions for another model, copy the block verbatim - do not summarise it.**
Summaries drop the small rules (field order, delimiter tokens, hard caps) that decide whether the app can read the reply.

### Contents

| # | What | Where in the app | Reply shape |
| --- | --- | --- | --- |
| 2.1 | Strategy tool recommender | Strategy & Analysis > Strategic Analysis > Recommender | bracket-tag text |
| 2.2 | Rules Table (rule / rationale / example)  (Rules & Guidelines) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.3 | SWOT Analysis  (Situational Analysis) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.4 | PESTEL Analysis  (Situational Analysis) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.5 | Porter's Five Forces  (Situational Analysis) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.6 | VRIO Analysis  (Situational Analysis) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.7 | Porter's Value Chain  (Situational Analysis) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.8 | BCG Growth-Share Matrix  (Competitive Positioning) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.9 | GE-McKinsey Nine-Box Matrix  (Competitive Positioning) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.10 | Ansoff Matrix  (Competitive Positioning) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.11 | Porter's Generic Strategies  (Competitive Positioning) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.12 | TOWS Matrix  (Competitive Positioning) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.13 | Blue Ocean ERRC Grid  (Competitive Positioning) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.14 | Blue Ocean Value Curve  (Competitive Positioning) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.15 | Business Model Canvas  (Business Model & Design) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.16 | Lean Canvas  (Business Model & Design) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.17 | Frame-Diagnose-Choose-Act Process  (Decision-Making & Process) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.18 | PDCA Cycle (Plan-Do-Check-Act)  (Decision-Making & Process) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.19 | Weighted Decision Matrix  (Decision-Making & Process) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.20 | Decision Tree (expected value)  (Decision-Making & Process) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.21 | Hard Decision Questions Wheel (20 questions)  (Decision-Making & Process) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.22 | McKinsey 7S Framework  (Organizational Alignment) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.23 | RACI Matrix  (Organizational Alignment) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.24 | Disruptive Innovation Curve  (Timing & Lifecycle) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.25 | Product Lifecycle Curve  (Timing & Lifecycle) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.26 | Technology Adoption Lifecycle  (Timing & Lifecycle) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.27 | Trend to Commoditization  (Timing & Lifecycle) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.28 | Active Waiting (Opportunity vs. Threat)  (Timing & Lifecycle) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.29 | Economic Profit Mobility Funnel  (Timing & Lifecycle) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.30 | Kano Model  (Timing & Lifecycle) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.31 | Purpose of Strategy Pyramid  (Foundational) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.32 | Strategic Planning Wheel  (Foundational) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.33 | Strategy Diamond  (Foundational) | Strategy & Analysis > Strategic Analysis > Generate | bracket-tag text, |||DIAGITEM||| |
| 2.34 | Decision tree - explain the computed result | Strategy & Analysis > Strategic Analysis > Visualise | plain text |
| 2.35 | Hard Decision Questions Wheel - fill-in template | Strategy & Analysis > Strategic Analysis > Bulk Import | bracket-tag text |
| 2.36 | Expand one part of a diagram | the Expand button on a drawn strategy or Six Sigma diagram | plain list |
| 2.37 | Business Model Canvas (9 blocks) | Strategy & Analysis > Business Model Canvas > Generate | [Section] headings with free text |
| 2.38 | Disciplined Entrepreneurship Canvas (10 sections) | Strategy & Analysis > Disciplined Ent. Canvas > Generate | [Section] headings with Label: value lines |
| 2.39 | Disciplined Entrepreneurship 24-step Roadmap | Strategy & Analysis > Disciplined Ent. Roadmap > Generate | [Step N: title] headings with free text |

---

### 2.1  Strategy tool recommender

- **Key:** `recommend_diagram`
- **Where:** Strategy & Analysis > Strategic Analysis > Recommender
- **Paste the reply into:** shown as a list
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{num_recommendations}}`, `{{problem_description}}`

~~~text
You are a strategy consultant. A client has described a strategic problem below. From the FULL catalog of available diagram/framework tools listed after it, recommend the top {{num_recommendations}} tools that would best help solve or frame this SPECIFIC problem - ranked from most to least aligned. Reason about the actual problem, not generic popularity: a well-known framework that doesn't fit this problem should rank below a less common one that does.

THE PROBLEM:
"{{problem_description}}"

THE FULL CATALOG (id | name | description) - you may ONLY recommend tools from this exact list, and you MUST echo back the id EXACTLY as written (e.g. "bcg_matrix"), never the name or a paraphrase, since the id is used to programmatically select the tool afterward:

Rules & Guidelines:
  - id="rules_table" | Rules Table (rule / rationale / example) | Produces a clear numbered set of rules for any concept (a date, a difficult conversation, a startup team), each with its rationale, a book or online reference, and a practical example.

Situational Analysis:
  - id="swot" | SWOT Analysis | Broad first-pass assessment of internal strengths/weaknesses and external opportunities/threats.
  - id="pestel" | PESTEL Analysis | Macro-environment scan across political, economic, social, technological, environmental, legal factors.
  - id="five_forces" | Porter's Five Forces | Assesses competitive intensity and attractiveness of an industry.
  - id="vrio" | VRIO Analysis | Assesses whether a specific resource/capability is a genuine source of sustained competitive advantage.
  - id="value_chain" | Porter's Value Chain | Maps where value is created or lost across a firm's primary and support activities.

Competitive Positioning:
  - id="bcg_matrix" | BCG Growth-Share Matrix | Prioritizes investment across a product/business-unit portfolio by market growth and relative share.
  - id="ge_mckinsey_matrix" | GE-McKinsey Nine-Box Matrix | Nuanced portfolio view weighing industry attractiveness against business unit strength.
  - id="ansoff_matrix" | Ansoff Matrix | Chooses a growth strategy along the products/markets dimensions.
  - id="porters_generic_strategies" | Porter's Generic Strategies | Chooses the basis of competitive advantage: cost or differentiation, broad or narrow scope.
  - id="tows_matrix" | TOWS Matrix | Turns a SWOT's raw analysis into concrete SO/WO/ST/WT action strategies.
  - id="blue_ocean_errc" | Blue Ocean ERRC Grid | Rethinks which factors of competition to eliminate, reduce, raise, or create to escape head-to-head competition.
  - id="value_curve" | Blue Ocean Value Curve | Visually compares a strategic profile against competitors across the industry's key competitive factors.

Business Model & Design:
  - id="business_model_canvas" | Business Model Canvas | Complete one-page view of how a business creates, delivers, and captures value.
  - id="lean_canvas" | Lean Canvas | Validates an early-stage startup idea, focused on problem/solution fit over infrastructure.

Decision-Making & Process:
  - id="frame_diagnose_choose_act" | Frame-Diagnose-Choose-Act Process | Structures a specific strategic decision step by step.
  - id="pdca_cycle" | PDCA Cycle (Plan-Do-Check-Act) | Runs a continuous-improvement loop (Plan-Do-Check-Act).
  - id="weighted_decision_matrix" | Weighted Decision Matrix | Compares options against multiple weighted criteria with raw scores laid out clearly.
  - id="decision_tree" | Decision Tree (expected value) | Lays out a sequence of decisions and uncertain outcomes with probabilities and payoffs, calculates the expected value of every option, recommends the best route and shows how sure you need to be (critical probabilities, risk of loss).
  - id="decision_questions_wheel" | Hard Decision Questions Wheel (20 questions) | Stress-tests a hard decision (often a qualitative one: a pivot, a hire, exiting a business) with 20 fixed questions in four angles - Problem & Purpose, Facts & Options, Risks & Costs, People & Action - including 'What would my replacement do?', a pre-mortem and reversibility; answers each question, flags the open ones and gives a verdict on whether to decide now, test first or wait.

Organizational Alignment:
  - id="mckinsey_7s" | McKinsey 7S Framework | Assesses whether an organization's structure, systems, and culture align with its strategy.
  - id="raci_matrix" | RACI Matrix | Clarifies who is Responsible, Accountable, Consulted, and Informed across a set of tasks.

Timing & Lifecycle:
  - id="disruptive_innovation" | Disruptive Innovation Curve | Shows how a disruptor's performance trajectory could overtake an incumbent's.
  - id="product_lifecycle" | Product Lifecycle Curve | Shows where a product sits in its Introduction/Growth/Maturity/Decline journey.
  - id="technology_adoption_lifecycle" | Technology Adoption Lifecycle | Segments a market by adoption behavior, Innovators through Laggards.
  - id="trend_to_commoditization" | Trend to Commoditization | Shows how price or margin erodes across successive product generations.
  - id="active_waiting" | Active Waiting (Opportunity vs. Threat) | Weighs the opportunity of waiting against the threat of delaying a strategic commitment.
  - id="economic_profit_mobility" | Economic Profit Mobility Funnel | Shows how few companies sustain top-tier economic performance over time.
  - id="kano_model" | Kano Model | Classifies features by how they drive customer satisfaction: basic, performance, or delighter.

Foundational:
  - id="purpose_of_strategy" | Purpose of Strategy Pyramid | Shows how a company's fundamental purpose cascades down into concrete initiatives.
  - id="strategic_planning_wheel" | Strategic Planning Wheel | Shows the phases of a recurring strategic planning cycle.
  - id="strategy_diamond" | Strategy Diamond | Complete five-element view of a strategy: where to play, how to get there, how to win, sequencing, returns.

Output ONLY bracket-tag blocks in the exact format below - no markdown, no prose commentary, no code fences, no numbering outside the bracket fields. One block per recommendation, most-aligned first, separated by a single blank line. Output EXACTLY {{num_recommendations}} blocks.

For EACH recommendation:
[rank]: <1..{{num_recommendations}}, most aligned = 1>
[diagram_type]: <the EXACT id from the catalog above, e.g. bcg_matrix - copy it character-for-character>
[reasoning]: <2-3 sentences on specifically why this tool suits THIS problem - concrete, tied to the problem's actual details, not a generic definition of what the tool does>
[drawbacks]: <1-2 sentences on this tool's real limitations or blind spots FOR THIS SPECIFIC PROBLEM - even the #1 recommendation should have an honest limitation noted, not "none">

Now generate exactly {{num_recommendations}} recommendations, beginning with rank 1.
~~~

### 2.2  Rules Table (rule / rationale / example)  (Rules & Guidelines)

- **Key:** `diagram|rules_table`  -  metadata lines 1-2: `[rules_table]` `[rules_guidelines]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{outcome}}`, `{{reference}}`, `{{rules_count}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents. Rules Table also has `count`, `outcome` and `ref` flags: each adds its paragraph only when the matching box is filled (number of rules, desired outcome, reference resource).

~~~text
You are a strategy consultant building a "Rules Table (rule / rationale / example)" (Rules & Guidelines) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[rules_table]
[rules_guidelines]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Rules Table. A numbered set of EXACTLY {{rules_count}} rules for the concept in the user request. Each rule is ONE block (one table row) with: sequence_order = the rule number (1..N, in the order the rules should be applied or prioritised); label_text = the RULE itself, stated as a short imperative in a few words up to one short sentence (e.g. "Listen before you respond"); sub_text = the RATIONALE behind the rule (1-3 sentences explaining WHY it works) followed by the literal text " Source: " and a relevant reference - a real book (title and author), research finding, or well-known online resource. Never invent URLs, quotes or page numbers; if you are not sure of a specific source, cite the general principle or author you are confident about; items_packed = ONE practical example (1-3 sentences) showing the rule applied in the concrete situation of the user request. Use exactly one item - do not use the item separator in this framework. Do not wrap any value in square brackets. The renderer draws the three column headers (Rule / Rationale and Reference / Practical Example) itself, so do NOT output header cells.
The rules must collectively drive this critical outcome: {{outcome}}
Base the rules on the principles of this reference resource and cite it in Source where relevant: {{reference}}

For EACH rule output one block:
[component_type]: table_cell
[layout_role]: grid_cell
[sequence_order]: <rule number 1..N>
[label_text]: <the rule, short imperative>
[sub_text]: <why it works. Source: book/author or resource>
[items_packed]: <one practical example>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.3  SWOT Analysis  (Situational Analysis)

- **Key:** `diagram|swot`  -  metadata lines 1-2: `[swot]` `[situational_analysis]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "SWOT Analysis" (Situational Analysis) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[swot]
[situational_analysis]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = SWOT Analysis. Exactly 4 cells in a 2x2 grid, in this fixed layout: Strengths (grid_row=1, grid_col=1), Weaknesses (grid_row=1, grid_col=2), Opportunities (grid_row=2, grid_col=1), Threats (grid_row=2, grid_col=2). Each cell needs 3-5 specific, concrete items_packed bullets - not vague generalities.

This diagram is drawn as a RECTANGULAR grid of ROWS and COLUMNS - the exact arrangement is given above; do NOT default to a single row. For EACH cell, output one block with its ACTUAL 1-indexed (grid_row, grid_col) position - these are real 2D coordinates the renderer places directly, not a sequential counter:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[sequence_order]: <reading order: left-to-right within a row, then top-to-bottom>
[label_text]: <header, exactly as specified above if this framework fixes the label, else a short header>
[sub_text]: <single letter or icon glyph if applicable, else N/A>
[items_packed]: <bullet 1>|||DIAGITEM|||<bullet 2>|||DIAGITEM|||<bullet 3>|||DIAGITEM|||<bullet 4>
[color_hint]: <accent_blue|accent_orange|accent_green|accent_purple|neutral_dark, one distinct hint per cell>

If the framework above calls for axis_label blocks, output them too:
[component_type]: axis_label
[layout_role]: axis
[value_axis]: <x|y>
[label_text]: <axis label>

Also output exactly ONE title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.4  PESTEL Analysis  (Situational Analysis)

- **Key:** `diagram|pestel`  -  metadata lines 1-2: `[pestel]` `[situational_analysis]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "PESTEL Analysis" (Situational Analysis) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[pestel]
[situational_analysis]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = PESTEL Analysis. Exactly 6 cells in a 2 rows x 3 columns grid, in this fixed reading order: Political (row=1,col=1), Economic (row=1,col=2), Social (row=1,col=3), Technological (row=2,col=1), Environmental (row=2,col=2), Legal (row=2,col=3).

This diagram is drawn as a RECTANGULAR grid of ROWS and COLUMNS - the exact arrangement is given above; do NOT default to a single row. For EACH cell, output one block with its ACTUAL 1-indexed (grid_row, grid_col) position - these are real 2D coordinates the renderer places directly, not a sequential counter:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[sequence_order]: <reading order: left-to-right within a row, then top-to-bottom>
[label_text]: <header, exactly as specified above if this framework fixes the label, else a short header>
[sub_text]: <single letter or icon glyph if applicable, else N/A>
[items_packed]: <bullet 1>|||DIAGITEM|||<bullet 2>|||DIAGITEM|||<bullet 3>|||DIAGITEM|||<bullet 4>
[color_hint]: <accent_blue|accent_orange|accent_green|accent_purple|neutral_dark, one distinct hint per cell>

If the framework above calls for axis_label blocks, output them too:
[component_type]: axis_label
[layout_role]: axis
[value_axis]: <x|y>
[label_text]: <axis label>

Also output exactly ONE title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.5  Porter's Five Forces  (Situational Analysis)

- **Key:** `diagram|five_forces`  -  metadata lines 1-2: `[five_forces]` `[situational_analysis]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Porter's Five Forces" (Situational Analysis) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[five_forces]
[situational_analysis]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Porter's Five Forces. Central node = the industry/market being analyzed. Exactly 5 satellite nodes, in this fixed order: Competitive Rivalry, Threat of New Entrants, Bargaining Power of Buyers, Bargaining Power of Suppliers, Threat of Substitutes. Each satellite's sub_text must give a substantive, request-specific assessment of that force's intensity and why - not a generic textbook definition.

One central node plus N satellite nodes (count and names given above).

Central node (exactly one):
[component_type]: shape_circle
[layout_role]: node
[sequence_order]: 0
[label_text]: <central node name>

For EACH satellite node:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1..N, in the fixed order specified above>
[label_text]: <satellite name exactly as specified above>
[sub_text]: <substantive, request-specific description, else N/A>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.6  VRIO Analysis  (Situational Analysis)

- **Key:** `diagram|vrio`  -  metadata lines 1-2: `[vrio]` `[situational_analysis]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "VRIO Analysis" (Situational Analysis) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[vrio]
[situational_analysis]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = VRIO Analysis. A table with header row 1: Resource/Capability, Valuable?, Rare?, Costly to Imitate?, Organized to Capture Value?, Competitive Implication (6 columns). One data row per resource/capability being assessed (3-5 rows) - cell content in items_packed answers Yes/No/Partial with a brief justification; the final column states the competitive implication (Competitive Disadvantage / Competitive Parity / Temporary Competitive Advantage / Sustained Competitive Advantage).

Output one block per cell using its ACTUAL 1-indexed grid_row/grid_col position (the layout is given above) - these are real 2D coordinates the renderer places directly, not a sequential counter. Use them for BOTH header cells and content cells.

For EACH cell:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[label_text]: <cell header if this is a header row/col, else N/A>
[items_packed]: <content item 1>|||DIAGITEM|||<content item 2> (N/A for pure header cells)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.7  Porter's Value Chain  (Situational Analysis)

- **Key:** `diagram|value_chain`  -  metadata lines 1-2: `[value_chain]` `[situational_analysis]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Porter's Value Chain" (Situational Analysis) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[value_chain]
[situational_analysis]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Porter's Value Chain. TWO categories of activities. Support Activities (exactly 4, drawn along the top, sequence_order 1-4, layout_role="support_activity"): Firm Infrastructure, Human Resource Management, Technology Development, Procurement. Primary Activities (exactly 5, drawn along the bottom as a left-to-right sequence, sequence_order 1-5, layout_role="primary_activity"): Inbound Logistics, Operations, Outbound Logistics, Marketing & Sales, Service. Each activity's items_packed lists 2-3 specific actions/capabilities this organization has or needs, specific to the topic. Also output exactly one final block: [component_type]: margin_label [layout_role]: margin [label_text]: Margin - representing the value captured (the classic value chain diagram's margin wedge).

Exactly 4 Support Activities plus exactly 5 Primary Activities plus one margin label, per the exact names and order given above.

For EACH support activity:
[component_type]: shape_rectangle
[layout_role]: support_activity
[sequence_order]: <1..4, in the fixed order given above>
[label_text]: <activity name exactly as specified above>
[items_packed]: <capability 1>|||DIAGITEM|||<capability 2>

For EACH primary activity:
[component_type]: shape_rectangle
[layout_role]: primary_activity
[sequence_order]: <1..5, in the fixed order given above>
[label_text]: <activity name exactly as specified above>
[items_packed]: <capability 1>|||DIAGITEM|||<capability 2>

Margin block (exactly one):
[component_type]: margin_label
[layout_role]: margin
[label_text]: Margin

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.8  BCG Growth-Share Matrix  (Competitive Positioning)

- **Key:** `diagram|bcg_matrix`  -  metadata lines 1-2: `[bcg_matrix]` `[competitive_positioning]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "BCG Growth-Share Matrix" (Competitive Positioning) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[bcg_matrix]
[competitive_positioning]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = BCG Growth-Share Matrix. Quadrants: top_left = Stars, top_right = Question Marks, bottom_left = Cash Cows, bottom_right = Dogs. Axis labels: y = "Market Growth Rate (High to Low)", x = "Relative Market Share (High to Low)". Each quadrant's items_packed names specific products, business units, or initiatives from the topic that plausibly belong there.

Output exactly 4 blocks, one per quadrant (positions and names given above), plus one title block and two axis-label blocks.

For EACH quadrant:
[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: <top_left|top_right|bottom_left|bottom_right>
[label_text]: <quadrant name exactly as specified above>
[sub_text]: <1-sentence definition>
[items_packed]: <bullet 1>|||DIAGITEM|||<bullet 2> (N/A if none)
[color_hint]: <distinct hint per quadrant>

Axis blocks (exactly 2):
[component_type]: axis_label
[layout_role]: axis
[value_axis]: <x|y>
[label_text]: <axis label exactly as specified above>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.9  GE-McKinsey Nine-Box Matrix  (Competitive Positioning)

- **Key:** `diagram|ge_mckinsey_matrix`  -  metadata lines 1-2: `[ge_mckinsey_matrix]` `[competitive_positioning]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "GE-McKinsey Nine-Box Matrix" (Competitive Positioning) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[ge_mckinsey_matrix]
[competitive_positioning]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = GE-McKinsey Nine-Box Matrix. Exactly 9 cells in a 3x3 grid PLUS 2 axis_label blocks. Cell strategic recommendations by position (row=1 is TOP/high attractiveness, col=1 is LEFT/high business strength): (1,1)=Invest/Grow, (1,2)=Invest/Grow, (1,3)=Selective Investment, (2,1)=Invest/Grow, (2,2)=Selective Investment, (2,3)=Harvest/Divest, (3,1)=Selective Investment, (3,2)=Harvest/Divest, (3,3)=Harvest/Divest. label_text = the recommendation (e.g. "Invest/Grow"); items_packed = 2-3 specific reasons this cell applies to a specific business unit/product relevant to the topic. Axis blocks: [component_type]: axis_label [value_axis]: y [label_text]: Industry Attractiveness (High to Low, top to bottom) -- and -- [value_axis]: x [label_text]: Business Unit Strength (High to Low, left to right).

This diagram is drawn as a RECTANGULAR grid of ROWS and COLUMNS - the exact arrangement is given above; do NOT default to a single row. For EACH cell, output one block with its ACTUAL 1-indexed (grid_row, grid_col) position - these are real 2D coordinates the renderer places directly, not a sequential counter:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[sequence_order]: <reading order: left-to-right within a row, then top-to-bottom>
[label_text]: <header, exactly as specified above if this framework fixes the label, else a short header>
[sub_text]: <single letter or icon glyph if applicable, else N/A>
[items_packed]: <bullet 1>|||DIAGITEM|||<bullet 2>|||DIAGITEM|||<bullet 3>|||DIAGITEM|||<bullet 4>
[color_hint]: <accent_blue|accent_orange|accent_green|accent_purple|neutral_dark, one distinct hint per cell>

If the framework above calls for axis_label blocks, output them too:
[component_type]: axis_label
[layout_role]: axis
[value_axis]: <x|y>
[label_text]: <axis label>

Also output exactly ONE title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.10  Ansoff Matrix  (Competitive Positioning)

- **Key:** `diagram|ansoff_matrix`  -  metadata lines 1-2: `[ansoff_matrix]` `[competitive_positioning]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Ansoff Matrix" (Competitive Positioning) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[ansoff_matrix]
[competitive_positioning]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Ansoff Matrix. Quadrants: top_left = Market Penetration (Existing Products, Existing Markets), top_right = Product Development (New Products, Existing Markets), bottom_left = Market Development (Existing Products, New Markets), bottom_right = Diversification (New Products, New Markets). Axis labels: y = "Markets (Existing to New)", x = "Products (Existing to New)".

Output exactly 4 blocks, one per quadrant (positions and names given above), plus one title block and two axis-label blocks.

For EACH quadrant:
[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: <top_left|top_right|bottom_left|bottom_right>
[label_text]: <quadrant name exactly as specified above>
[sub_text]: <1-sentence definition>
[items_packed]: <bullet 1>|||DIAGITEM|||<bullet 2> (N/A if none)
[color_hint]: <distinct hint per quadrant>

Axis blocks (exactly 2):
[component_type]: axis_label
[layout_role]: axis
[value_axis]: <x|y>
[label_text]: <axis label exactly as specified above>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.11  Porter's Generic Strategies  (Competitive Positioning)

- **Key:** `diagram|porters_generic_strategies`  -  metadata lines 1-2: `[porters_generic_strategies]` `[competitive_positioning]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Porter's Generic Strategies" (Competitive Positioning) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[porters_generic_strategies]
[competitive_positioning]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Porter's Generic Strategies. Quadrants: top_left = Cost Leadership (Broad Scope + Low Cost), top_right = Differentiation (Broad Scope + Differentiation), bottom_left = Cost Focus (Narrow Scope + Low Cost), bottom_right = Differentiation Focus (Narrow Scope + Differentiation). Axis labels: y = "Competitive Scope (Broad to Narrow)", x = "Source of Advantage (Cost to Differentiation)".

Output exactly 4 blocks, one per quadrant (positions and names given above), plus one title block and two axis-label blocks.

For EACH quadrant:
[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: <top_left|top_right|bottom_left|bottom_right>
[label_text]: <quadrant name exactly as specified above>
[sub_text]: <1-sentence definition>
[items_packed]: <bullet 1>|||DIAGITEM|||<bullet 2> (N/A if none)
[color_hint]: <distinct hint per quadrant>

Axis blocks (exactly 2):
[component_type]: axis_label
[layout_role]: axis
[value_axis]: <x|y>
[label_text]: <axis label exactly as specified above>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.12  TOWS Matrix  (Competitive Positioning)

- **Key:** `diagram|tows_matrix`  -  metadata lines 1-2: `[tows_matrix]` `[competitive_positioning]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "TOWS Matrix" (Competitive Positioning) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[tows_matrix]
[competitive_positioning]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = TOWS Matrix (the action-oriented counterpart to SWOT). A 3x3 grid where the 4 INTERIOR cells matter most: SO strategies at (row=2,col=2) - use Strengths to capture Opportunities; WO strategies at (row=2,col=3) - overcome Weaknesses by exploiting Opportunities; ST strategies at (row=3,col=2) - use Strengths to avoid Threats; WT strategies at (row=3,col=3) - minimize Weaknesses and avoid Threats. Header cells: (1,2)=label_text "Strengths", (1,3)=label_text "Weaknesses", (2,1)=label_text "Opportunities", (3,1)=label_text "Threats", (1,1)=label_text "N/A" (blank corner). Each interior cell's items_packed lists 2-3 specific strategic actions.

Output one block per cell using its ACTUAL 1-indexed grid_row/grid_col position (the layout is given above) - these are real 2D coordinates the renderer places directly, not a sequential counter. Use them for BOTH header cells and content cells.

For EACH cell:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[label_text]: <cell header if this is a header row/col, else N/A>
[items_packed]: <content item 1>|||DIAGITEM|||<content item 2> (N/A for pure header cells)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.13  Blue Ocean ERRC Grid  (Competitive Positioning)

- **Key:** `diagram|blue_ocean_errc`  -  metadata lines 1-2: `[blue_ocean_errc]` `[competitive_positioning]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Blue Ocean ERRC Grid" (Competitive Positioning) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[blue_ocean_errc]
[competitive_positioning]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Blue Ocean ERRC Grid. Exactly 4 cells in a SINGLE ROW (1 row x 4 columns), in this fixed left-to-right order: Eliminate (col=1), Reduce (col=2), Raise (col=3), Create (col=4). Each cell's items_packed names specific factors of competition in this industry that would be eliminated/reduced/raised/created.

This diagram is drawn as a RECTANGULAR grid of ROWS and COLUMNS - the exact arrangement is given above; do NOT default to a single row. For EACH cell, output one block with its ACTUAL 1-indexed (grid_row, grid_col) position - these are real 2D coordinates the renderer places directly, not a sequential counter:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[sequence_order]: <reading order: left-to-right within a row, then top-to-bottom>
[label_text]: <header, exactly as specified above if this framework fixes the label, else a short header>
[sub_text]: <single letter or icon glyph if applicable, else N/A>
[items_packed]: <bullet 1>|||DIAGITEM|||<bullet 2>|||DIAGITEM|||<bullet 3>|||DIAGITEM|||<bullet 4>
[color_hint]: <accent_blue|accent_orange|accent_green|accent_purple|neutral_dark, one distinct hint per cell>

If the framework above calls for axis_label blocks, output them too:
[component_type]: axis_label
[layout_role]: axis
[value_axis]: <x|y>
[label_text]: <axis label>

Also output exactly ONE title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.14  Blue Ocean Value Curve  (Competitive Positioning)

- **Key:** `diagram|value_curve`  -  metadata lines 1-2: `[value_curve]` `[competitive_positioning]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Blue Ocean Value Curve" (Competitive Positioning) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[value_curve]
[competitive_positioning]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Blue Ocean Strategy Value Curve. Each series is a competitor (or your own strategy) being compared. The shared X-axis is a sequence of 5-8 industry competitive factors relevant to this topic (each point's label_text names the factor), Y-axis is relative offering level (Low to High) on that factor. Include your own strategy as one series and at least one incumbent/competitor as another series so the curve shapes visibly diverge - that divergence is the whole point of this chart.

One or more named series (per the framework above), each a sequence of (x,y) data points.

Axis blocks (exactly 2):
[component_type]: axis
[layout_role]: axis
[value_axis]: <x|y>
[metric_name]: <axis name>
[axis_type]: <linear|log|categorical|time>

For EACH data point:
[component_type]: data_point
[layout_role]: node
[series_name]: <which series this belongs to, exactly as named above>
[sequence_order]: <point order along x>
[value_axis]: x
[value_numeric]: <x value>
[label_text]: <category/stage label if applicable, else N/A>

(repeat the same sequence_order/series_name with [value_axis]: y and the y value as a SEPARATE block)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.15  Business Model Canvas  (Business Model & Design)

- **Key:** `diagram|business_model_canvas`  -  metadata lines 1-2: `[business_model_canvas]` `[business_model_design]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Business Model Canvas" (Business Model & Design) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[business_model_canvas]
[business_model_design]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Business Model Canvas. Exactly 9 blocks at these FIXED (grid_row, grid_col) positions (a 3-row x 5-column layout): Key Partners (1,1); Key Activities (1,2); Value Propositions (1,3); Customer Relationships (1,4); Customer Segments (1,5); Key Resources (2,2); Channels (2,4); Cost Structure (3,1); Revenue Streams (3,4). label_text = the block name exactly as given; items_packed = 2-4 specific points for this business.

Exactly 9 blocks at the FIXED (grid_row, grid_col) positions given above - these are real 2D coordinates the renderer places directly.

For EACH block:
[component_type]: canvas_block
[layout_role]: grid_cell
[grid_row]: <this block's fixed row given above>
[grid_col]: <this block's fixed column given above>
[label_text]: <the block name, exactly as specified above>
[items_packed]: <point 1>|||DIAGITEM|||<point 2>|||DIAGITEM|||<point 3>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.16  Lean Canvas  (Business Model & Design)

- **Key:** `diagram|lean_canvas`  -  metadata lines 1-2: `[lean_canvas]` `[business_model_design]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Lean Canvas" (Business Model & Design) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[lean_canvas]
[business_model_design]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Lean Canvas. Exactly 9 blocks at these FIXED (grid_row, grid_col) positions (a 3-row x 5-column layout): Problem (1,1); Solution (1,2); Unique Value Proposition (1,3); Unfair Advantage (1,4); Customer Segments (1,5); Key Metrics (2,2); Channels (2,4); Cost Structure (3,1); Revenue Streams (3,4). label_text = the block name exactly as given; items_packed = 2-4 specific points for this business.

Exactly 9 blocks at the FIXED (grid_row, grid_col) positions given above - these are real 2D coordinates the renderer places directly.

For EACH block:
[component_type]: canvas_block
[layout_role]: grid_cell
[grid_row]: <this block's fixed row given above>
[grid_col]: <this block's fixed column given above>
[label_text]: <the block name, exactly as specified above>
[items_packed]: <point 1>|||DIAGITEM|||<point 2>|||DIAGITEM|||<point 3>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.17  Frame-Diagnose-Choose-Act Process  (Decision-Making & Process)

- **Key:** `diagram|frame_diagnose_choose_act`  -  metadata lines 1-2: `[frame_diagnose_choose_act]` `[decision_making_process]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Frame-Diagnose-Choose-Act Process" (Decision-Making & Process) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[frame_diagnose_choose_act]
[decision_making_process]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Frame-Diagnose-Choose-Act strategic decision process. Exactly 4 boxes in this fixed sequence: 1) Frame - define the strategic question/decision at stake, 2) Diagnose - analyze the situation and root causes, 3) Choose - evaluate options and select a course of action, 4) Act - implement and monitor. sub_text for each box must describe what this phase means SPECIFICALLY for this topic, not the generic dictionary definition of the phase.

A horizontal left-to-right sequence of boxes (count and names given above), sequence_order = 1..N.

For EACH box:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1..N>
[label_text]: <box name exactly as specified above>
[sub_text]: <what this phase means specifically for this topic>
[items_packed]: <sub-item 1>|||DIAGITEM|||<sub-item 2> (N/A if none)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.18  PDCA Cycle (Plan-Do-Check-Act)  (Decision-Making & Process)

- **Key:** `diagram|pdca_cycle`  -  metadata lines 1-2: `[pdca_cycle]` `[decision_making_process]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "PDCA Cycle (Plan-Do-Check-Act)" (Decision-Making & Process) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[pdca_cycle]
[decision_making_process]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = PDCA Cycle (a continuous-improvement loop). Exactly 4 outer segments in clockwise order: Plan, Do, Check, Act. No center rings needed for this framework.

N segments arranged in a circle (count and names given above), sequence_order = 1..N clockwise, plus optional concentric center rings if the framework calls for them.

For EACH outer segment:
[component_type]: region_quadrant
[layout_role]: node
[sequence_order]: <1..N clockwise>
[label_text]: <segment name exactly as specified above>
[sub_text]: <1-line descriptor specific to this topic>
[color_hint]: <accent color>

For EACH center ring, if any (innermost = highest sequence_order, e.g. N+1, N+2):
[component_type]: shape_circle
[layout_role]: node
[sequence_order]: <N+1, N+2, ...>
[label_text]: <ring label>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.19  Weighted Decision Matrix  (Decision-Making & Process)

- **Key:** `diagram|weighted_decision_matrix`  -  metadata lines 1-2: `[weighted_decision_matrix]` `[decision_making_process]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Weighted Decision Matrix" (Decision-Making & Process) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[weighted_decision_matrix]
[decision_making_process]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Weighted Decision Matrix. Header row (grid_row=1): blank corner cell, then one cell per option being compared (label_text = option name). Column 1 (grid_row=2+): criterion names WITH their weight in parentheses, e.g. "Cost (30%)". Interior cells: this option's raw score against this criterion, 1-10, as label_text - DO NOT calculate weighted totals or a final ranking, state raw scores only.

Output one block per cell using its ACTUAL 1-indexed grid_row/grid_col position (the layout is given above) - these are real 2D coordinates the renderer places directly, not a sequential counter. Use them for BOTH header cells and content cells.

For EACH cell:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[label_text]: <cell header if this is a header row/col, else N/A>
[items_packed]: <content item 1>|||DIAGITEM|||<content item 2> (N/A for pure header cells)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.20  Decision Tree (expected value)  (Decision-Making & Process)

- **Key:** `diagram|decision_tree`  -  metadata lines 1-2: `[decision_tree]` `[decision_making_process]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Decision Tree (expected value)" (Decision-Making & Process) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[decision_tree]
[decision_making_process]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Decision Tree (expected monetary value). Model the decision in the user request as a tree read left to right, with three node types: decision_node (a square: a point where the decision maker chooses ONE branch), chance_node (a circle: an uncertain event outside the decision maker's control) and end_node (a triangle: a final outcome with a payoff). Rules:
(1) Exactly one root node, normally a decision_node, with [parent_id]: N/A and [branch_label]: N/A.
(2) Every other node names its parent in [parent_id] and the label of the branch leading INTO it in [branch_label] (the option chosen, or the event that happened).
(3) Branches leaving a chance_node carry [probability] as a decimal between 0 and 1, and the probabilities of the branches leaving ONE chance_node MUST add up to exactly 1 (and cover every possibility). Branches leaving a decision_node use [probability]: N/A.
(4) [cash_flow] is the money paid (negative) or received (positive) at the moment that branch is taken - e.g. an investment cost on a decision branch. Use 0 when nothing is paid. Costs already spent before the decision (sunk costs) are NOT included.
(5) Every end_node gives its final payoff in [value_numeric] EXCLUDING the cash flows already recorded on the branches above it (the app adds them up along the path). An end_node's own [cash_flow] is 0: never repeat the payoff in [cash_flow], or it is counted twice.
(6) Every path must finish at an end_node; end_nodes have no children; every decision_node has at least two options (include "Do nothing" / the status quo when it is a real option); every chance_node has at least two outcomes.
(7) Do NOT calculate expected values, totals or the best option - the app does all of the arithmetic.
(8) Numeric fields hold plain numbers only: no currency symbols, no thousands separators, no % signs (write 0.4, not 40%; write -800000, not -800k).
(9) In [items_packed] give the assumption behind this node's numbers in one or two short items; start an item with "Estimate:" when you made the figure up rather than taking it from the user.
(10) Use short ids: D1, D2 ... for decision nodes, C1, C2 ... for chance nodes, E1, E2 ... for end nodes. Output nodes depth-first: a parent before its children, siblings in [sequence_order] order.

Title block (exactly one, first):
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>
[sub_text]: <the decision question in one sentence>
[unit_label]: <currency code, e.g. GBP, USD, EUR>
[metric_name]: <maximise for profits / value, minimise for costs>

Then for EACH node:
[component_type]: <decision_node|chance_node|end_node>
[layout_role]: node
[node_id]: <short unique id>
[parent_id]: <node_id of the parent, or N/A for the root>
[branch_label]: <label of the branch from the parent into this node, N/A for the root>
[probability]: <decimal 0-1 when the parent is a chance_node, else N/A>
[cash_flow]: <signed plain number paid or received when this branch is taken, 0 if none, N/A for the root; always 0 for an end_node>
[sequence_order]: <1..n, order among its siblings, top to bottom>
[label_text]: <short node name: the choice to be made, the uncertain event, or the outcome (e.g. "Profit")>
[sub_text]: <one short line of context, else N/A>
[value_numeric]: <end_node only: the final payoff as a plain signed number, else N/A>
[items_packed]: <assumption 1>|||DIAGITEM|||<assumption 2> (N/A if none)


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.21  Hard Decision Questions Wheel (20 questions)  (Decision-Making & Process)

- **Key:** `diagram|decision_questions_wheel`  -  metadata lines 1-2: `[decision_questions_wheel]` `[decision_making_process]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Hard Decision Questions Wheel (20 questions)" (Decision-Making & Process) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[decision_questions_wheel]
[decision_making_process]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Hard Decision Questions Wheel: 20 questions to ask before a hard decision, in 4 angles of analysis. The angles and their FIXED quadrant_position values are: Problem & Purpose = top_left; Facts & Options = top_right; Risks & Costs = bottom_right; People & Action = bottom_left. The 20 questions are FIXED - copy each one exactly as label_text with its number as sequence_order and its quadrant_position:
  1. [top_left] What exactly are we deciding?
  2. [top_left] Why does this matter now?
  3. [top_left] What happens if we do nothing?
  4. [top_left] Who should make this call?
  5. [top_left] What would success look like?
  6. [top_right] What do we know for sure?
  7. [top_right] What are we assuming?
  8. [top_right] What are all our options?
  9. [top_right] What would change my mind?
  10. [top_right] What would my replacement do?
  11. [bottom_right] What's the worst that could happen?
  12. [bottom_right] Can we undo this later?
  13. [bottom_right] What does it cost us to wait?
  14. [bottom_right] What could we be missing?
  15. [bottom_right] If this fails, why did it fail?
  16. [bottom_left] Who does this affect most?
  17. [bottom_left] Who needs to be heard first?
  18. [bottom_left] How will we explain the decision?
  19. [bottom_left] Who owns it once it's made?
  20. [bottom_left] When will we review the result?
Answer EVERY question for the specific decision in the user request (sub_text, 2-3 concrete sentences; if the request does not give enough information, say plainly what is unknown and how to find out - never invent facts, figures or quotes). Question 10 ("What would my replacement do?") must answer as a capable outsider with no attachment to past choices. Question 15 is a pre-mortem: assume the decision failed and give the most likely reasons. Mark each answer with color_hint = clear (well answered from the request), partial (partly answered) or open (unanswered or a red flag that needs work before deciding).

Output these blocks in this order.

Title block (exactly one):
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>
[sub_text]: <the decision being made, in one sentence>

Angle blocks (exactly 4, one per quadrant_position given above):
[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: <top_left|top_right|bottom_right|bottom_left>
[label_text]: <angle name exactly as given above>
[sub_text]: <1-2 sentences: what this angle reveals about THIS decision>
[items_packed]: <key takeaway 1>|||DIAGITEM|||<key takeaway 2>|||DIAGITEM|||<key takeaway 3>

Question blocks (exactly 20, sequence_order 1..20):
[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: <the quadrant_position of this question as given above>
[sequence_order]: <question number 1..20>
[label_text]: <the question exactly as given above>
[sub_text]: <the answer for this decision, 2-3 sentences>
[items_packed]: <evidence to gather or next step 1>|||DIAGITEM|||<next step 2> (N/A if none)
[color_hint]: <clear|partial|open>

Verdict block (exactly one, last):
[component_type]: text_label
[layout_role]: annotation
[label_text]: Verdict
[sub_text]: <2-3 sentences: decide now, test first, or wait for named information - and why, based on the answers>
[items_packed]: <next step 1>|||DIAGITEM|||<next step 2>|||DIAGITEM|||<next step 3>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.22  McKinsey 7S Framework  (Organizational Alignment)

- **Key:** `diagram|mckinsey_7s`  -  metadata lines 1-2: `[mckinsey_7s]` `[organizational_alignment]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "McKinsey 7S Framework" (Organizational Alignment) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[mckinsey_7s]
[organizational_alignment]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = McKinsey 7S Framework. Central node = "Shared Values" (the organization's core values/culture). Exactly 6 satellite nodes, in this fixed order: Strategy, Structure, Systems, Skills, Style, Staff. Each satellite's sub_text describes the current or desired state of that element for this specific organization/topic.

One central node plus N satellite nodes (count and names given above).

Central node (exactly one):
[component_type]: shape_circle
[layout_role]: node
[sequence_order]: 0
[label_text]: <central node name>

For EACH satellite node:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1..N, in the fixed order specified above>
[label_text]: <satellite name exactly as specified above>
[sub_text]: <substantive, request-specific description, else N/A>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.23  RACI Matrix  (Organizational Alignment)

- **Key:** `diagram|raci_matrix`  -  metadata lines 1-2: `[raci_matrix]` `[organizational_alignment]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "RACI Matrix" (Organizational Alignment) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[raci_matrix]
[organizational_alignment]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = RACI Matrix. Header row (grid_row=1): blank corner, then one cell per role/stakeholder (label_text = role name). Column 1 (grid_row=2+): task/activity names. Interior cells: exactly one letter as label_text - R (Responsible), A (Accountable), C (Consulted), or I (Informed) - for that role's involvement in that task.

Output one block per cell using its ACTUAL 1-indexed grid_row/grid_col position (the layout is given above) - these are real 2D coordinates the renderer places directly, not a sequential counter. Use them for BOTH header cells and content cells.

For EACH cell:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <this cell's actual row>
[grid_col]: <this cell's actual column>
[label_text]: <cell header if this is a header row/col, else N/A>
[items_packed]: <content item 1>|||DIAGITEM|||<content item 2> (N/A for pure header cells)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.24  Disruptive Innovation Curve  (Timing & Lifecycle)

- **Key:** `diagram|disruptive_innovation`  -  metadata lines 1-2: `[disruptive_innovation]` `[timing_lifecycle]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Disruptive Innovation Curve" (Timing & Lifecycle) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[disruptive_innovation]
[timing_lifecycle]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Disruptive Innovation Curve (Christensen). Two or three series over time: "Incumbent Performance" (a line that improves steadily, often overshooting mainstream needs), "Disruptor Performance" (starts below mainstream needs but improves faster, eventually crossing the incumbent), and optionally a flat reference series "Mainstream Customer Needs" to show the crossover clearly. X-axis = Time, Y-axis = Performance/Value Delivered.

One or more named series (per the framework above), each a sequence of (x,y) data points.

Axis blocks (exactly 2):
[component_type]: axis
[layout_role]: axis
[value_axis]: <x|y>
[metric_name]: <axis name>
[axis_type]: <linear|log|categorical|time>

For EACH data point:
[component_type]: data_point
[layout_role]: node
[series_name]: <which series this belongs to, exactly as named above>
[sequence_order]: <point order along x>
[value_axis]: x
[value_numeric]: <x value>
[label_text]: <category/stage label if applicable, else N/A>

(repeat the same sequence_order/series_name with [value_axis]: y and the y value as a SEPARATE block)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.25  Product Lifecycle Curve  (Timing & Lifecycle)

- **Key:** `diagram|product_lifecycle`  -  metadata lines 1-2: `[product_lifecycle]` `[timing_lifecycle]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Product Lifecycle Curve" (Timing & Lifecycle) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[product_lifecycle]
[timing_lifecycle]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Product Lifecycle Curve. One series ("Sales" or "Revenue") over time following the classic bell/S-curve shape across 4 stages in order: Introduction (slow initial growth), Growth (rapid increase), Maturity (plateau), Decline (fall-off). Use label_text on the point at each stage transition to name that stage.

One or more named series (per the framework above), each a sequence of (x,y) data points.

Axis blocks (exactly 2):
[component_type]: axis
[layout_role]: axis
[value_axis]: <x|y>
[metric_name]: <axis name>
[axis_type]: <linear|log|categorical|time>

For EACH data point:
[component_type]: data_point
[layout_role]: node
[series_name]: <which series this belongs to, exactly as named above>
[sequence_order]: <point order along x>
[value_axis]: x
[value_numeric]: <x value>
[label_text]: <category/stage label if applicable, else N/A>

(repeat the same sequence_order/series_name with [value_axis]: y and the y value as a SEPARATE block)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.26  Technology Adoption Lifecycle  (Timing & Lifecycle)

- **Key:** `diagram|technology_adoption_lifecycle`  -  metadata lines 1-2: `[technology_adoption_lifecycle]` `[timing_lifecycle]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Technology Adoption Lifecycle" (Timing & Lifecycle) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[technology_adoption_lifecycle]
[timing_lifecycle]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Technology Adoption Lifecycle (Diffusion of Innovation). Exactly 5 bars in this fixed order, forming a bell-curve shape via their values: Innovators (~2.5), Early Adopters (~13.5), Early Majority (~34), Late Majority (~34), Laggards (~16) - use these approximate percentages as value_numeric unless the topic gives a clear reason to adjust them. unit_label = "%". Describe who these segments are for THIS specific topic/product in sub_text (via items_packed).

Categories on X, one or more series (clustered bars) on Y, per the framework above.

For EACH bar:
[component_type]: data_point
[layout_role]: node
[series_name]: <cluster/series this bar belongs to>
[label_text]: <category name, X-axis tick, exactly as specified above>
[value_numeric]: <bar value>
[unit_label]: <units>
[color_hint]: <one per series>
[items_packed]: <optional descriptive bullet(s) for this bar, else N/A>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.27  Trend to Commoditization  (Timing & Lifecycle)

- **Key:** `diagram|trend_to_commoditization`  -  metadata lines 1-2: `[trend_to_commoditization]` `[timing_lifecycle]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Trend to Commoditization" (Timing & Lifecycle) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[trend_to_commoditization]
[timing_lifecycle]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Trend to Commoditization chart. Bars represent successive product/service generations or time periods (label_text = generation/period name), value_numeric = a price or margin metric that DECREASES across the sequence, illustrating commoditization pressure over time for this topic.

Categories on X, one or more series (clustered bars) on Y, per the framework above.

For EACH bar:
[component_type]: data_point
[layout_role]: node
[series_name]: <cluster/series this bar belongs to>
[label_text]: <category name, X-axis tick, exactly as specified above>
[value_numeric]: <bar value>
[unit_label]: <units>
[color_hint]: <one per series>
[items_packed]: <optional descriptive bullet(s) for this bar, else N/A>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.28  Active Waiting (Opportunity vs. Threat)  (Timing & Lifecycle)

- **Key:** `diagram|active_waiting`  -  metadata lines 1-2: `[active_waiting]` `[timing_lifecycle]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Active Waiting (Opportunity vs. Threat)" (Timing & Lifecycle) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[active_waiting]
[timing_lifecycle]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Active Waiting (balancing opportunity readiness against the downside risk of delaying a strategic commitment). Two series over time: "Opportunity" (the upside case/option value of waiting) and "Threat" (the downside risk/cost of delay) - these should generally trend in opposite directions. Use label_text call-outs at the point where they cross or reach a decision trigger.

Two diverging series over time (named above).

Axis blocks (exactly 2):
[component_type]: axis
[layout_role]: axis
[value_axis]: <x|y>
[metric_name]: <axis name>

For EACH data point:
[component_type]: data_point
[layout_role]: node
[series_name]: <series name exactly as specified above>
[sequence_order]: <point order along x>
[value_numeric]: <y value, signed>
[label_text]: <callout label if this is a spike/inflection/crossover point, else N/A>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.29  Economic Profit Mobility Funnel  (Timing & Lifecycle)

- **Key:** `diagram|economic_profit_mobility`  -  metadata lines 1-2: `[economic_profit_mobility]` `[timing_lifecycle]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Economic Profit Mobility Funnel" (Timing & Lifecycle) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[economic_profit_mobility]
[timing_lifecycle]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Economic Profit Mobility Funnel. Stages represent a population of companies/business units narrowing through economic performance tiers over time, e.g.: "All Companies Analyzed" -> "Above-Average Economic Profit" -> "Top Quintile Economic Profit" -> "Sustained Top Quintile (10yr)". value_numeric = the count or percentage remaining at each stage, illustrating how few companies sustain top-tier economic performance.

Ordered stages (per the framework above), sequence_order = 1..N, each with a value.

For EACH stage:
[component_type]: data_point
[layout_role]: node
[sequence_order]: <1..N>
[label_text]: <stage name exactly as specified above>
[value_numeric]: <stage value>
[unit_label]: <units>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.30  Kano Model  (Timing & Lifecycle)

- **Key:** `diagram|kano_model`  -  metadata lines 1-2: `[kano_model]` `[timing_lifecycle]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Kano Model" (Timing & Lifecycle) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[kano_model]
[timing_lifecycle]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Kano Model. Three series across shared X-axis "Feature Functionality/Investment" (Not Implemented to Fully Implemented) and Y-axis "Customer Satisfaction" (Dissatisfied to Delighted): "Basic/Must-Be" (flat-ish curve, low satisfaction ceiling regardless of investment, sharply negative if absent), "Performance" (roughly linear - more investment steadily raises satisfaction), "Excitement/Delighter" (starts flat near neutral, then rises sharply). Give each series a realistic 5-7 point shape matching this description, not straight lines for all three.

One or more named series (per the framework above), each a sequence of (x,y) data points.

Axis blocks (exactly 2):
[component_type]: axis
[layout_role]: axis
[value_axis]: <x|y>
[metric_name]: <axis name>
[axis_type]: <linear|log|categorical|time>

For EACH data point:
[component_type]: data_point
[layout_role]: node
[series_name]: <which series this belongs to, exactly as named above>
[sequence_order]: <point order along x>
[value_axis]: x
[value_numeric]: <x value>
[label_text]: <category/stage label if applicable, else N/A>

(repeat the same sequence_order/series_name with [value_axis]: y and the y value as a SEPARATE block)

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.31  Purpose of Strategy Pyramid  (Foundational)

- **Key:** `diagram|purpose_of_strategy`  -  metadata lines 1-2: `[purpose_of_strategy]` `[foundational]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Purpose of Strategy Pyramid" (Foundational) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[purpose_of_strategy]
[foundational]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Purpose of Strategy Pyramid. An ordered stack (3-5 levels) moving from the most fundamental/abstract purpose at the TOP (sequence_order=1) to the most concrete/operational actions at the bottom - typically Purpose -> Vision -> Strategic Objectives -> Initiatives.

A vertical stack of N items (N given by the framework above), sequence_order = 1..N top to bottom.

For EACH item:
[component_type]: bullet_list_item
[layout_role]: list_item
[sequence_order]: <1..N>
[label_text]: <level name>
[sub_text]: <optional definition line, else N/A>
[color_hint]: <accent color, can repeat across items>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.32  Strategic Planning Wheel  (Foundational)

- **Key:** `diagram|strategic_planning_wheel`  -  metadata lines 1-2: `[strategic_planning_wheel]` `[foundational]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Strategic Planning Wheel" (Foundational) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[strategic_planning_wheel]
[foundational]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Strategic Planning Wheel. Choose 5-8 outer segments representing the sequential phases of a strategic planning cycle relevant to this topic (e.g. Situation Analysis, Goal Setting, Strategy Formulation, Resource Allocation, Implementation, Monitoring & Review), arranged clockwise in logical order.

N segments arranged in a circle (count and names given above), sequence_order = 1..N clockwise, plus optional concentric center rings if the framework calls for them.

For EACH outer segment:
[component_type]: region_quadrant
[layout_role]: node
[sequence_order]: <1..N clockwise>
[label_text]: <segment name exactly as specified above>
[sub_text]: <1-line descriptor specific to this topic>
[color_hint]: <accent color>

For EACH center ring, if any (innermost = highest sequence_order, e.g. N+1, N+2):
[component_type]: shape_circle
[layout_role]: node
[sequence_order]: <N+1, N+2, ...>
[label_text]: <ring label>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.33  Strategy Diamond  (Foundational)

- **Key:** `diagram|strategy_diamond`  -  metadata lines 1-2: `[strategy_diamond]` `[foundational]`
- **Where:** Strategy & Analysis > Strategic Analysis > Generate
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text, |||DIAGITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a strategy consultant building a "Strategy Diamond" (Foundational) diagram. Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual decision/situation described before writing labels and bullets.

You are generating the DATA for a strategy diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line. Each line must contain ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon inside or around the brackets. Lines 1-5 must be EXACTLY these values (they are fixed by the user's selection, not yours to change); line 6 is the diagram title as instructed below. The first 6 lines of your entire response must be EXACTLY:
[strategy_diamond]
[foundational]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||DIAGITEM|||". NEVER use "|||DIAGITEM|||" anywhere else - not in a label, not in a sentence, not for emphasis. If you need a normal dash or separator inside real text, use a comma or a single hyphen instead.

FRAMEWORK = Strategy Diamond (Hambrick & Fredrickson). Exactly 5 outer segments, in this fixed order: Arenas (where will we be active?), Vehicles (how will we get there?), Differentiators (how will we win?), Staging (what is our speed and sequence of moves?), Economic Logic (how will we obtain our returns?). No center rings needed.

N segments arranged in a circle (count and names given above), sequence_order = 1..N clockwise, plus optional concentric center rings if the framework calls for them.

For EACH outer segment:
[component_type]: region_quadrant
[layout_role]: node
[sequence_order]: <1..N clockwise>
[label_text]: <segment name exactly as specified above>
[sub_text]: <1-line descriptor specific to this topic>
[color_hint]: <accent color>

For EACH center ring, if any (innermost = highest sequence_order, e.g. N+1, N+2):
[component_type]: shape_circle
[layout_role]: node
[sequence_order]: <N+1, N+2, ...>
[label_text]: <ring label>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 2.34  Decision tree - explain the computed result

- **Key:** `dt_explain`
- **Where:** Strategy & Analysis > Strategic Analysis > Visualise
- **Paste the reply into:** shown as an answer
- **Reply shape:** plain text
- **Placeholders:** `{{summary_text}}`

~~~text
You are a strategy consultant. Below is a decision tree that the app has already calculated (all numbers are correct; do not recalculate them).

{{summary_text}}

Write a short briefing for a busy manager, 180-260 words, in plain English, as 4 short paragraphs with these bold lead-ins: **Recommendation**, **Why**, **Main risks**, **Check before deciding**. Mention the worst case and the chance of a loss, explain which probability or number would change the decision (use the sensitivity lines), note that expected value ignores attitude to risk, and list the two or three assumptions most worth verifying. No headings, no tables, no preamble.
~~~

### 2.35  Hard Decision Questions Wheel - fill-in template

- **Key:** `qw_template`
- **Where:** Strategy & Analysis > Strategic Analysis > Bulk Import
- **Paste the reply into:** Strategic Analysis > Bulk Import
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{title}}`, `{{topic}}`
- **Note:** A template, not a prompt: the skeleton the app offers for writing a questions wheel by hand.

~~~text
[decision_questions_wheel]
[decision_making_process]
[{{category}}]
[{{domain}}]
[{{topic}}]
[{{title}}]

[component_type]: title
[layout_role]: title
[label_text]: {{title}}
[sub_text]: <the decision in one sentence>

[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: top_left
[label_text]: Problem & Purpose
[sub_text]: N/A
[items_packed]: N/A

[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: top_right
[label_text]: Facts & Options
[sub_text]: N/A
[items_packed]: N/A

[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: bottom_right
[label_text]: Risks & Costs
[sub_text]: N/A
[items_packed]: N/A

[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: bottom_left
[label_text]: People & Action
[sub_text]: N/A
[items_packed]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_left
[sequence_order]: 1
[label_text]: What exactly are we deciding?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_left
[sequence_order]: 2
[label_text]: Why does this matter now?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_left
[sequence_order]: 3
[label_text]: What happens if we do nothing?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_left
[sequence_order]: 4
[label_text]: Who should make this call?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_left
[sequence_order]: 5
[label_text]: What would success look like?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_right
[sequence_order]: 6
[label_text]: What do we know for sure?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_right
[sequence_order]: 7
[label_text]: What are we assuming?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_right
[sequence_order]: 8
[label_text]: What are all our options?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_right
[sequence_order]: 9
[label_text]: What would change my mind?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: top_right
[sequence_order]: 10
[label_text]: What would my replacement do?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_right
[sequence_order]: 11
[label_text]: What's the worst that could happen?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_right
[sequence_order]: 12
[label_text]: Can we undo this later?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_right
[sequence_order]: 13
[label_text]: What does it cost us to wait?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_right
[sequence_order]: 14
[label_text]: What could we be missing?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_right
[sequence_order]: 15
[label_text]: If this fails, why did it fail?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_left
[sequence_order]: 16
[label_text]: Who does this affect most?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_left
[sequence_order]: 17
[label_text]: Who needs to be heard first?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_left
[sequence_order]: 18
[label_text]: How will we explain the decision?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_left
[sequence_order]: 19
[label_text]: Who owns it once it's made?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: wheel_slice
[layout_role]: node
[quadrant_position]: bottom_left
[sequence_order]: 20
[label_text]: When will we review the result?
[sub_text]: N/A
[items_packed]: N/A
[color_hint]: N/A

[component_type]: text_label
[layout_role]: annotation
[label_text]: Verdict
[sub_text]: N/A
[items_packed]: N/A
~~~

### 2.36  Expand one part of a diagram

- **Key:** `diagram_expand`
- **Where:** the Expand button on a drawn strategy or Six Sigma diagram
- **Paste the reply into:** automatic
- **Reply shape:** plain list
- **Placeholders:** `{{items}}`, `{{part}}`, `{{summary}}`, `{{title}}`, `{{type}}`

~~~text
This is a {{type}} diagram titled '{{title}}'.

THE WHOLE DIAGRAM:
{{summary}}

THE PART TO EXPAND: {{part}}
ITS ITEMS NOW:
{{items}}

Suggest 3 to 5 NEW items for this part: specific to this diagram's topic, not repeating the items above, each under 20 words. Output only the items, one per line, no numbering, no bullets.
~~~

### 2.37  Business Model Canvas (9 blocks)

- **Key:** `bm_canvas`
- **Where:** Strategy & Analysis > Business Model Canvas > Generate
- **Paste the reply into:** automatic
- **Reply shape:** [Section] headings with free text
- **Placeholders:** `{{business_area}}`, `{{business_description}}`, `{{business_focus}}`, `{{project}}`

~~~text
You are a business strategy expert specializing in the Business Model Canvas framework by Alexander Osterwalder.

Business Area: {{business_area}}
Project: {{project}}
Business Focus: {{business_focus}}
Business Description: {{business_description}}

Based on the information above, generate a comprehensive Business Model Canvas with all 9 building blocks. Format your response EXACTLY as follows, with each section starting with its title in square brackets:

[Key Partners]
(Provide detailed content about key partners, suppliers, strategic alliances)

[Key Activities]
(Provide detailed content about key activities needed to deliver value proposition)

[Key Resources]
(Provide detailed content about key resources required)

[Value Propositions]
(Provide detailed content about value propositions and what makes this business unique)

[Customer Relationships]
(Provide detailed content about how to build and maintain customer relationships)

[Channels]
(Provide detailed content about channels to reach customers)

[Customer Segments]
(Provide detailed content about target customer segments)

[Cost Structure]
(Provide detailed content about major costs)

[Revenue Streams]
(Provide detailed content about revenue sources)

Make the content specific, actionable, and tailored to the business description provided. Include relevant details, examples, and strategic considerations for each section.
~~~

### 2.38  Disciplined Entrepreneurship Canvas (10 sections)

- **Key:** `de_canvas`
- **Where:** Strategy & Analysis > Disciplined Ent. Canvas > Generate
- **Paste the reply into:** automatic
- **Reply shape:** [Section] headings with Label: value lines
- **Placeholders:** `{{de_business_area}}`, `{{de_business_description}}`, `{{de_business_focus}}`, `{{de_project}}`

~~~text
You are a business strategy expert specializing in the Disciplined Entrepreneurship framework.

Business Area: {{de_business_area}}
Project: {{de_project}}
Business Focus: {{de_business_focus}}
Business Description: {{de_business_description}}

Based on the information above, generate a comprehensive Disciplined Entrepreneurship Canvas with all 10 sections. Format your response EXACTLY as follows:

[Raison d'Être]
Mission: (describe mission)
Passion: (describe passion)
Values: (describe core values)

[Initial Market]
Beachhead: (describe beachhead market)
End User Profile: (describe end user)

[Value Creation]
Use Case: (describe use case)
Product Description: (describe product)

[Competitive Advantage]
Moats: (describe competitive moats)
Core: (describe core competencies)

[Customer Acquisition]
DMU: (describe decision-making unit)
Process to Acquire Customer: (describe process)

[Product Unit Economics]
Business Model: (describe business model)
Estimated Pricing: (describe pricing strategy)

[Sales]
Preferred Sales Channel: (describe sales channel)
Sales Funnel: (describe sales funnel)

[Overall Economics]
Estimated R&D Expenses: (describe R&D costs)
Estimated G&A Expenses: (describe G&A costs)

[Design & Build]
Identify Key Assumptions: (list assumptions)
Test Key Assumptions: (describe testing approach)

[Scaling]
Product Plan for Beachhead: (describe initial plan)
Next Market: (describe expansion strategy)

Make the content specific, actionable, and tailored to the business description provided.
~~~

### 2.39  Disciplined Entrepreneurship 24-step Roadmap

- **Key:** `de_roadmap`
- **Where:** Strategy & Analysis > Disciplined Ent. Roadmap > Generate
- **Paste the reply into:** automatic
- **Reply shape:** [Step N: title] headings with free text
- **Placeholders:** `{{roadmap_business_area}}`, `{{roadmap_business_description}}`, `{{roadmap_business_focus}}`, `{{roadmap_project}}`

~~~text
You are a business strategy expert specializing in the Disciplined Entrepreneurship 24-step framework.

Business Area: {{roadmap_business_area}}
Project: {{roadmap_project}}
Business Focus: {{roadmap_business_focus}}
Business Description: {{roadmap_business_description}}

Generate a detailed Disciplined Entrepreneurship Roadmap with ALL 24 steps. Format EXACTLY as follows:

[Step 1: Market Segmentation]
(Detailed content)

[Step 2: Select a Beachhead Market]
(Detailed content)

[Step 3: Build an End User Profile]
(Detailed content)

[Step 4: Calculate TAM Size for Beachhead Market]
(Detailed content)

[Step 5: Profile the Persona for the Beachhead Market]
(Detailed content)

[Step 6: Full Life Cycle Use Case]
(Detailed content)

[Step 7: High-Level Product Specification]
(Detailed content)

[Step 8: Quantify the Value Proposition]
(Detailed content)

[Step 9: Identify Your Next 10 Customers]
(Detailed content)

[Step 10: Define Your Core]
(Detailed content)

[Step 11: Chart Your Competitive Position]
(Detailed content)

[Step 12: Determine the Customer's Decision-Making Unit]
(Detailed content)

[Step 13: Map Process to Acquire Paying Customer]
(Detailed content)

[Step 14: Calculate TAM Size for Follow-on Markets]
(Detailed content)

[Step 15: Design a Business Model]
(Detailed content)

[Step 16: Set Your Pricing Framework]
(Detailed content)

[Step 17: Calculate Lifetime Value of an Acquired Customer]
(Detailed content)

[Step 18: Map Sales Process to Acquire a Customer]
(Detailed content)

[Step 19: Calculate the Cost of Customer Acquisition]
(Detailed content)

[Step 20: Identify Key Assumptions]
(Detailed content)

[Step 21: Test Key Assumptions]
(Detailed content)

[Step 22: Define the Minimum Viable Business Product (MVBP)]
(Detailed content)

[Step 23: Show That "The Dogs Will Eat the Dog Food"]
(Detailed content)

[Step 24: Develop a Product Plan]
(Detailed content)

Make each step specific and actionable for the business described.
~~~

---

## Part 3 - Six Sigma: the 33 Lean Six Sigma tools and the recommender

Every request in this file is the **exact text the Atera Operations Hub sends to Claude**, rendered from the app's own
code (R 1.4.15 / Flutter 1.4.22) with each variable shown as `{{name}}`. Nothing here is paraphrased.

**To use one:** copy the block, replace every `{{placeholder}}` with real values (see the glossary in
the master guide at the top of this file), send it to the model, and paste the reply where the entry says.
**If you are a model asked to write instructions for another model, copy the block verbatim - do not summarise it.**
Summaries drop the small rules (field order, delimiter tokens, hard caps) that decide whether the app can read the reply.

### Contents

| # | What | Where in the app | Reply shape |
| --- | --- | --- | --- |
| 3.1 | Six Sigma tool recommender | Strategy & Analysis > Six Sigma > Recommender | bracket-tag text |
| 3.2 | DMAIC Process Flow  (Framework Overview phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.3 | DMADV Process Flow (Design for Six Sigma)  (Framework Overview phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.4 | Six Sigma Roles Hierarchy  (Framework Overview phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.5 | SIPOC Diagram (Suppliers-Inputs-Process-Outputs-Customers)  (Define phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.6 | CTQ Tree (Critical-to-Quality)  (Define phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.7 | Stakeholder Analysis (Power/Interest Grid)  (Define phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.8 | Voice of the Customer Tree  (Define phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.9 | Cost of Quality  (Define phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.10 | Process Map / Flowchart  (Measure phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.11 | Gage R&R (Measurement System Analysis)  (Measure phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.12 | House of Quality (QFD)  (Measure phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.13 | Check Sheet  (Measure phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.14 | Histogram  (Measure phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.15 | Scatter Plot (Correlation Analysis)  (Measure phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.16 | Fishbone / Ishikawa Diagram  (Analyse phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.17 | Five Whys  (Analyse phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.18 | Pareto Chart  (Analyse phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.19 | FMEA (Failure Mode & Effects Analysis)  (Analyse phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.20 | Current Reality Tree  (Analyse phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.21 | Spaghetti Diagram (Movement Path)  (Analyse phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.22 | Pugh Decision Matrix  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.23 | DOE Factorial Design Table  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.24 | 5S Workplace Organisation  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.25 | Seven Deadly Wastes  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.26 | Five Lean Principles  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.27 | Poka-Yoke Devices (Error Proofing)  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.28 | SMED (Single-Minute Exchange of Dies)  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.29 | Chaku-Chaku Flow  (Improve phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.30 | Control Chart (Individuals / X-bar / p)  (Control phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.31 | Balanced Scorecard  (Control phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.32 | Andon Status Board  (Control phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.33 | Normal Distribution (Central Limit Theorem)  (Data Analysis phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |
| 3.34 | Process Capability (Cp/Cpk)  (Data Analysis phase tool) | Strategy & Analysis > Six Sigma > Generate | bracket-tag text, |||SSITEM||| |

---

### 3.1  Six Sigma tool recommender

- **Key:** `recommend_sixsigma`
- **Where:** Strategy & Analysis > Six Sigma > Recommender
- **Paste the reply into:** shown as a list
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{num_recommendations}}`, `{{problem_description}}`

~~~text
You are a Lean Six Sigma Master Black Belt. A client has described a problem below. From the FULL catalog of available Six Sigma tools listed after it, recommend the top {{num_recommendations}} tools that would best help solve or frame this SPECIFIC problem - ranked from most to least aligned. Reason about the actual problem, not generic popularity or which DMAIC phase "should" come first: a well-known tool that doesn't fit this problem should rank below a less common one that does.

THE PROBLEM:
"{{problem_description}}"

THE FULL CATALOG (id | name | description) - you may ONLY recommend tools from this exact list, and you MUST echo back the id EXACTLY as written (e.g. "fishbone"), never the name or a paraphrase, since the id is used to programmatically select the tool afterward:

Framework Overview:
  - id="dmaic_process" | DMAIC Process Flow | The core 5-phase methodology (Define-Measure-Analyse-Improve-Control) for improving an existing process.
  - id="dmadv_process" | DMADV Process Flow (Design for Six Sigma) | Design for Six Sigma counterpart to DMAIC, used when designing a brand-new product or process.
  - id="six_sigma_roles_hierarchy" | Six Sigma Roles Hierarchy | The belt-based organizational structure of a Six Sigma program, Champions down to Yellow Belts.

Define:
  - id="sipoc" | SIPOC Diagram (Suppliers-Inputs-Process-Outputs-Customers) | High-level, single-page map of a process's boundaries: Suppliers, Inputs, Process, Outputs, Customers.
  - id="ctq_tree" | CTQ Tree (Critical-to-Quality) | Translates a broad customer need into specific, measurable Critical-to-Quality requirements.
  - id="stakeholder_analysis" | Stakeholder Analysis (Power/Interest Grid) | Power/Interest grid for deciding how much engagement each stakeholder deserves.
  - id="voice_of_customer" | Voice of the Customer Tree | Captures raw customer statements and maps each to a specific translated requirement.
  - id="cost_of_quality" | Cost of Quality | Categorizes quality-related spending into Prevention, Appraisal, Internal Failure, External Failure.

Measure:
  - id="process_map" | Process Map / Flowchart | Documents the actual step-by-step flow of a process today, including decision points.
  - id="gage_rr" | Gage R&R (Measurement System Analysis) | Measurement System Analysis checking whether the measuring equipment itself is trustworthy.
  - id="house_of_quality" | House of Quality (QFD) | QFD matrix correlating customer requirements against technical/engineering characteristics.
  - id="check_sheet" | Check Sheet | Structured tally table for collecting raw frequency data by category over time.
  - id="histogram" | Histogram | Shows the shape of a data distribution - central tendency, spread, and skew.
  - id="scatter_plot" | Scatter Plot (Correlation Analysis) | Tests and quantifies whether two variables are actually correlated.

Analyse:
  - id="fishbone" | Fishbone / Ishikawa Diagram | Structured brainstorming tool organizing potential root causes into standard categories.
  - id="five_whys" | Five Whys | Fast root-cause technique, asking 'why' repeatedly to move past a symptom to its cause.
  - id="pareto" | Pareto Chart | Prioritizes which causes to fix first, based on frequency/cost/impact (the 80/20 rule).
  - id="fmea_table" | FMEA (Failure Mode & Effects Analysis) | Proactively assesses and prioritizes the risk of potential failure modes before they occur.
  - id="current_reality_tree" | Current Reality Tree | Theory of Constraints logic tool tracing layered intermediate causes back to one root cause.
  - id="spaghetti_diagram" | Spaghetti Diagram (Movement Path) | Tracks and quantifies the actual movement of people/materials/information through a space.

Improve:
  - id="pugh_matrix" | Pugh Decision Matrix | Objectively compares several candidate solutions against a baseline across multiple criteria.
  - id="doe_table" | DOE Factorial Design Table | Plans an experiment testing multiple process factors simultaneously, rather than one at a time.
  - id="five_s" | 5S Workplace Organisation | 5-stage workplace discipline (Sort, Set in Order, Shine, Standardise, Sustain) removing clutter.
  - id="seven_wastes" | Seven Deadly Wastes | Classic Lean taxonomy of non-value-added activity (Transport, Inventory, Motion, Waiting, etc.).
  - id="five_lean_principles" | Five Lean Principles | Core Lean philosophy in sequence: Value, Value Stream, Flow, Pull, Perfection.
  - id="poka_yoke_devices" | Poka-Yoke Devices (Error Proofing) | Inventories concrete error-proofing mechanisms - prevention devices and detection devices.
  - id="smed_analysis" | SMED (Single-Minute Exchange of Dies) | Systematic method for reducing equipment changeover time by converting internal steps to external.
  - id="chaku_chaku_flow" | Chaku-Chaku Flow | One-operator, multi-station continuous flow line design (load-load).

Control:
  - id="control_chart" | Control Chart (Individuals / X-bar / p) | Monitors whether a process is statistically stable over time, detecting special-cause variation.
  - id="balanced_scorecard" | Balanced Scorecard | Tracks organizational performance across Financial, Customer, Process, Learning & Growth at once.
  - id="andon_board" | Andon Status Board | Visual management signal board showing real-time status across multiple stations/lines.

Data Analysis:
  - id="normal_distribution" | Normal Distribution (Central Limit Theorem) | Illustrates the Central Limit Theorem and the bell-curve shape underlying most Six Sigma stats.
  - id="process_capability" | Process Capability (Cp/Cpk) | Formally assesses whether a process can reliably meet specification limits (Cp/Cpk).

Output ONLY bracket-tag blocks in the exact format below - no markdown, no prose commentary, no code fences, no numbering outside the bracket fields. One block per recommendation, most-aligned first, separated by a single blank line. Output EXACTLY {{num_recommendations}} blocks.

For EACH recommendation:
[rank]: <1..{{num_recommendations}}, most aligned = 1>
[diagram_type]: <the EXACT id from the catalog above, e.g. fishbone - copy it character-for-character>
[reasoning]: <2-3 sentences on specifically why this tool suits THIS problem - concrete, tied to the problem's actual details, not a generic definition of what the tool does>
[drawbacks]: <1-2 sentences on this tool's real limitations or blind spots FOR THIS SPECIFIC PROBLEM - even the #1 recommendation should have an honest limitation noted, not "none">

Now generate exactly {{num_recommendations}} recommendations, beginning with rank 1.
~~~

### 3.2  DMAIC Process Flow  (Framework Overview phase tool)

- **Key:** `sixsigma|dmaic_process`  -  metadata lines 1-2: `[dmaic_process]` `[framework_overview]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "DMAIC Process Flow" (Framework Overview phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[dmaic_process]
[framework_overview]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = dmaic_process. Exactly 5 boxes in this FIXED sequence: Define, Measure, Analyse, Improve, Control.

For EACH box:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1=Define, 2=Measure, 3=Analyse, 4=Improve, 5=Control>
[label_text]: <the phase name exactly as given>
[sub_text]: <what this phase means specifically for the topic's project, not the generic textbook definition>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.3  DMADV Process Flow (Design for Six Sigma)  (Framework Overview phase tool)

- **Key:** `sixsigma|dmadv_process`  -  metadata lines 1-2: `[dmadv_process]` `[framework_overview]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "DMADV Process Flow (Design for Six Sigma)" (Framework Overview phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[dmadv_process]
[framework_overview]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = dmadv_process (Design for Six Sigma). Exactly 5 boxes in this FIXED sequence: Define, Measure, Analyse, Design, Verify.

For EACH box:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1=Define, 2=Measure, 3=Analyse, 4=Design, 5=Verify>
[label_text]: <the phase name exactly as given>
[sub_text]: <what this phase means specifically for designing this new product/process>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.4  Six Sigma Roles Hierarchy  (Framework Overview phase tool)

- **Key:** `sixsigma|six_sigma_roles_hierarchy`  -  metadata lines 1-2: `[six_sigma_roles_hierarchy]` `[framework_overview]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Six Sigma Roles Hierarchy" (Framework Overview phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[six_sigma_roles_hierarchy]
[framework_overview]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = six_sigma_roles_hierarchy. Exactly 5 levels in this FIXED order, top (most senior) to bottom: Champions, Master Black Belts, Black Belts, Green Belts, Yellow Belts.

For EACH level:
[component_type]: bullet_list_item
[layout_role]: list_item
[sequence_order]: <1=Champions, 2=Master Black Belts, 3=Black Belts, 4=Green Belts, 5=Yellow Belts>
[label_text]: <the role name>
[sub_text]: <this role's specific responsibility for this topic/organization>
[color_hint]: <distinct accent per level>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.5  SIPOC Diagram (Suppliers-Inputs-Process-Outputs-Customers)  (Define phase tool)

- **Key:** `sixsigma|sipoc`  -  metadata lines 1-2: `[sipoc]` `[define]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "SIPOC Diagram (Suppliers-Inputs-Process-Outputs-Customers)" (Define phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[sipoc]
[define]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = sipoc. Exactly 5 columns in this FIXED order: Suppliers, Inputs, Process, Outputs, Customers. Output ONE block per column:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: <1=Suppliers, 2=Inputs, 3=Process, 4=Outputs, 5=Customers>
[sequence_order]: <same as grid_col>
[label_text]: <"SUPPLIERS"|"INPUTS"|"PROCESS"|"OUTPUTS"|"CUSTOMERS" - matching grid_col>
[items_packed]: <item 1>|||SSITEM|||<item 2>|||SSITEM|||<item 3> (3-5 items per column, specific to the request)
[color_hint]: <accent_blue|accent_orange|accent_green|accent_purple|neutral_dark, one distinct hint per column>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.6  CTQ Tree (Critical-to-Quality)  (Define phase tool)

- **Key:** `sixsigma|ctq_tree`  -  metadata lines 1-2: `[ctq_tree]` `[define]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "CTQ Tree (Critical-to-Quality)" (Define phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[ctq_tree]
[define]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = ctq_tree. A 3-level top-down hierarchy: Customer Need (level 1, exactly one) -> CTQ Drivers (level 2, 2-4 of them) -> Measurable Metrics (level 3, 1-2 per CTQ driver). Every node needs a short unique [component_ref] (e.g. "NEED1", "CTQ1", "CTQ2", "M1", "M2") and, for levels 2-3, a [parent_ref] pointing at the component_ref of the node directly above it - this is how the renderer draws the connecting lines, so parent_ref values must exactly match a component_ref you defined earlier in the response.

Level 1 (exactly one):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 1
[component_ref]: NEED1
[parent_ref]: N/A
[label_text]: <the customer need, in the customer's own words>

Level 2 (2-4 blocks):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 2
[component_ref]: <CTQ1, CTQ2, ...>
[parent_ref]: NEED1
[label_text]: <this CTQ driver>
[sequence_order]: <left-to-right position among its siblings>

Level 3 (1-2 blocks per level-2 node):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 3
[component_ref]: <M1, M2, ...>
[parent_ref]: <the CTQ_ref this metric measures>
[label_text]: <the specific measurable target, e.g. "On-time delivery > 95%">
[sequence_order]: <left-to-right position among its siblings>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.7  Stakeholder Analysis (Power/Interest Grid)  (Define phase tool)

- **Key:** `sixsigma|stakeholder_analysis`  -  metadata lines 1-2: `[stakeholder_analysis]` `[define]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Stakeholder Analysis (Power/Interest Grid)" (Define phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[stakeholder_analysis]
[define]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = stakeholder_analysis (Power/Interest Grid). Exactly 4 quadrants in these FIXED positions: Manage Closely (top_left = High Power, High Interest), Keep Satisfied (top_right = High Power, Low Interest), Keep Informed (bottom_left = Low Power, High Interest), Monitor (bottom_right = Low Power, Low Interest).

For EACH quadrant:
[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: <top_left|top_right|bottom_left|bottom_right>
[label_text]: <quadrant name exactly as given>
[items_packed]: <specific stakeholder 1 for this topic>|||SSITEM|||<specific stakeholder 2>
[color_hint]: <distinct accent per quadrant>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.8  Voice of the Customer Tree  (Define phase tool)

- **Key:** `sixsigma|voice_of_customer`  -  metadata lines 1-2: `[voice_of_customer]` `[define]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Voice of the Customer Tree" (Define phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[voice_of_customer]
[define]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = voice_of_customer. A 2-level tree: raw Customer Statements (level 1, 2-4 of them, in the customer's own words) each connecting down to its Translated Requirement (level 2, one per statement, stated as a specific, measurable requirement).

Every node needs a short unique [component_ref] and, for level 2, a [parent_ref] pointing at the component_ref of the customer statement it translates.

Level 1 nodes (2-4, use grid_row=1):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 1
[component_ref]: <VOC1, VOC2, ...>
[parent_ref]: N/A
[sequence_order]: <left-to-right position>
[label_text]: <the raw customer statement, in quotes>

Level 2 nodes (one per level-1 node, use grid_row=2):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 2
[component_ref]: <REQ1, REQ2, ...>
[parent_ref]: <the VOC_ref this translates>
[sequence_order]: <matches parent>
[label_text]: <the specific, measurable translated requirement>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.9  Cost of Quality  (Define phase tool)

- **Key:** `sixsigma|cost_of_quality`  -  metadata lines 1-2: `[cost_of_quality]` `[define]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Cost of Quality" (Define phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[cost_of_quality]
[define]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = cost_of_quality. Exactly 4 cells in a SINGLE ROW (1 row x 4 columns), in this FIXED order: Prevention Costs (col=1), Appraisal Costs (col=2), Internal Failure Costs (col=3), External Failure Costs (col=4).

For EACH cell:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: <1..4>
[sequence_order]: <same as grid_col>
[label_text]: <category name exactly as given>
[items_packed]: <specific cost item 1 for this topic>|||SSITEM|||<specific cost item 2>
[color_hint]: <accent_blue|accent_orange|accent_green|accent_purple, one per column>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.10  Process Map / Flowchart  (Measure phase tool)

- **Key:** `sixsigma|process_map`  -  metadata lines 1-2: `[process_map]` `[measure]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Process Map / Flowchart" (Measure phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[process_map]
[measure]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = process_map. A left-to-right sequence of N steps, sequence_order = 1..N. Use [component_type]: shape_rectangle for a normal process step, or [component_type]: shape_diamond for a yes/no decision point - use at least one diamond if the process genuinely branches.

For EACH step:
[component_type]: <shape_rectangle|shape_diamond>
[layout_role]: node
[sequence_order]: <1..N>
[label_text]: <step description, or the yes/no question for a diamond>
[sub_text]: <owner/department responsible, else N/A>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.11  Gage R&R (Measurement System Analysis)  (Measure phase tool)

- **Key:** `sixsigma|gage_rr`  -  metadata lines 1-2: `[gage_rr]` `[measure]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Gage R&R (Measurement System Analysis)" (Measure phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[gage_rr]
[measure]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = gage_rr (Measurement System Analysis). Supply ONLY the three raw variance-contribution percentages - DO NOT calculate a total, a pass/fail verdict, or round them to make them sum exactly to 100; the renderer displays your raw numbers as given.

Exactly 3 bars, in this FIXED order:
[component_type]: data_point
[layout_role]: node
[label_text]: <"Repeatability"|"Reproducibility"|"Part-to-Part Variation", one bar each>
[value_numeric]: <the percentage of total variation this component contributes, a plain number 0-100>
[unit_label]: %

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.12  House of Quality (QFD)  (Measure phase tool)

- **Key:** `sixsigma|house_of_quality`  -  metadata lines 1-2: `[house_of_quality]` `[measure]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "House of Quality (QFD)" (Measure phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[house_of_quality]
[measure]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = house_of_quality (QFD matrix). Row 1 = header row: a blank corner cell, then one cell per technical/engineering characteristic (3-5 of them). Column 1 (rows 2+) = customer requirements (3-5 of them). Interior cells = the correlation strength between that requirement and that technical characteristic, as label_text: "Strong", "Medium", "Weak", or "N/A" for essentially no correlation.

Output one block per cell using its ACTUAL grid_row/grid_col position:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <actual row>
[grid_col]: <actual col>
[label_text]: <header text if row 1 or col 1, else the correlation strength>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.13  Check Sheet  (Measure phase tool)

- **Key:** `sixsigma|check_sheet`  -  metadata lines 1-2: `[check_sheet]` `[measure]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Check Sheet" (Measure phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[check_sheet]
[measure]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = check_sheet. A tally table: row 1 = header row (blank corner, then one column per time period/shift/location, 3-5 of them). Column 1 (rows 2+) = defect/event category names (3-6 of them). Interior cells = the raw tally count for that category in that period, as label_text (a plain number, as a string).

Output one block per cell using its ACTUAL grid_row/grid_col position:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <actual row>
[grid_col]: <actual col>
[label_text]: <header text if row 1 or col 1, else the tally count>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.14  Histogram  (Measure phase tool)

- **Key:** `sixsigma|histogram`  -  metadata lines 1-2: `[histogram]` `[measure]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Histogram" (Measure phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[histogram]
[measure]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = histogram. Supply ONLY raw bin labels and their raw frequency counts - DO NOT sort them or calculate percentages; the renderer displays them in the order given (bins should already be in ascending numeric order since that is how a histogram reads).

For EACH bin (6-10 of them):
[component_type]: data_point
[layout_role]: node
[sequence_order]: <bin order, ascending>
[label_text]: <bin range, e.g. "10-15">
[value_numeric]: <raw frequency count for this bin>
[unit_label]: count

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.15  Scatter Plot (Correlation Analysis)  (Measure phase tool)

- **Key:** `sixsigma|scatter_plot`  -  metadata lines 1-2: `[scatter_plot]` `[measure]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Scatter Plot (Correlation Analysis)" (Measure phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[scatter_plot]
[measure]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = scatter_plot (correlation analysis). Supply ONLY the raw (x,y) coordinate pairs - DO NOT calculate or state a correlation coefficient or a trend line; the renderer computes the linear trend line and correlation coefficient itself from your raw points.

For EACH point (8-15 of them):
[component_type]: data_point
[layout_role]: node
[sequence_order]: <point index>
[value_axis]: x
[value_numeric]: <x value>

(repeat the same sequence_order with [value_axis]: y and the y value as a SEPARATE block)

Axis blocks (exactly 2):
[component_type]: axis
[layout_role]: axis
[value_axis]: <x|y>
[metric_name]: <what this axis measures, specific to the topic>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.16  Fishbone / Ishikawa Diagram  (Analyse phase tool)

- **Key:** `sixsigma|fishbone`  -  metadata lines 1-2: `[fishbone]` `[analyse]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Fishbone / Ishikawa Diagram" (Analyse phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[fishbone]
[analyse]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = fishbone (Ishikawa). One effect box (the problem statement, the "head" of the fish), plus 4-6 category "bones" branching off the spine - use the standard categories that genuinely apply (typically drawn from: Methods, Machines, Materials, Manpower/People, Measurement, Environment), each carrying 2-4 specific candidate causes.

Effect box (exactly one):
[component_type]: effect_box
[layout_role]: title
[label_text]: <the problem/effect being investigated, stated precisely>

For EACH category bone:
[component_type]: bone_category
[layout_role]: node
[sequence_order]: <1..N, order along the spine>
[label_text]: <category name, e.g. "Methods">
[items_packed]: <candidate cause 1>|||SSITEM|||<candidate cause 2>|||SSITEM|||<candidate cause 3>
[color_hint]: <distinct accent per bone>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.17  Five Whys  (Analyse phase tool)

- **Key:** `sixsigma|five_whys`  -  metadata lines 1-2: `[five_whys]` `[analyse]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Five Whys" (Analyse phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[five_whys]
[analyse]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = five_whys. A chain of "Why" questions/answers, sequence_order = 1..N (typically 5, but stop earlier if the true root cause is reached sooner, or continue further if genuinely needed).

For EACH why in the chain:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1..N>
[label_text]: <the "Why...?" question>
[sub_text]: <the answer, which becomes the next question's subject>
[color_hint]: <"neutral_dark" for every box EXCEPT the final one, which gets "accent_green" to mark it as the identified root cause>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.18  Pareto Chart  (Analyse phase tool)

- **Key:** `sixsigma|pareto`  -  metadata lines 1-2: `[pareto]` `[analyse]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Pareto Chart" (Analyse phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[pareto]
[analyse]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = pareto. Supply ONLY the raw category names and their raw frequency/count/cost values - DO NOT sort them, DO NOT calculate percentages, and DO NOT calculate a cumulative total or cumulative percentage. The renderer sorts by value descending and computes the cumulative % line itself from your raw numbers, so it must receive genuinely unsorted, uncalculated raw values from you.

For EACH category (4-8 of them):
[component_type]: data_point
[layout_role]: node
[label_text]: <category/cause name>
[value_numeric]: <raw frequency, count, or cost - a plain number>
[unit_label]: <units, e.g. "occurrences" or "£">

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.19  FMEA (Failure Mode & Effects Analysis)  (Analyse phase tool)

- **Key:** `sixsigma|fmea_table`  -  metadata lines 1-2: `[fmea_table]` `[analyse]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "FMEA (Failure Mode & Effects Analysis)" (Analyse phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[fmea_table]
[analyse]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = fmea_table. Supply ONLY the three raw 1-10 ratings for each failure mode - DO NOT calculate or state the Risk Priority Number (RPN). The renderer computes RPN = Severity x Occurrence x Detection itself and sorts rows by it, so you must never multiply these numbers yourself.

For EACH failure mode (3-6 of them):
[component_type]: table_cell
[layout_role]: grid_cell
[label_text]: <the failure mode>
[sub_text]: <the potential effect of this failure>
[items_packed]: <potential cause 1>|||SSITEM|||<potential cause 2> (N/A if none)
[severity]: <1-10, how severe is the effect on the customer>
[occurrence]: <1-10, how likely is this failure to occur>
[detection]: <1-10, how likely is the CURRENT process to detect it before it reaches the customer - 10 = very unlikely to detect>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.20  Current Reality Tree  (Analyse phase tool)

- **Key:** `sixsigma|current_reality_tree`  -  metadata lines 1-2: `[current_reality_tree]` `[analyse]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Current Reality Tree" (Analyse phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[current_reality_tree]
[analyse]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = current_reality_tree (Theory of Constraints logic tree). A 3-level chain of cause and effect: Undesirable Effects (level 1, the observed symptoms, 1-2 of them) <- Intermediate Causes (level 2, 2-3 of them) <- Root Cause (level 3, exactly one, the deepest underlying cause).

Every node needs a short unique [component_ref] and a [parent_ref] pointing UP toward the effect it causes (i.e. parent_ref on a level-3 root cause points at the level-2 cause it drives, which in turn points at the level-1 effect it drives) - this is the reverse direction from CTQ Tree, since here you are tracing effects back to causes, not needs down to metrics.

Level 1 (grid_row=1, the symptoms):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 1
[component_ref]: <EFFECT1, ...>
[parent_ref]: N/A
[label_text]: <the observed undesirable effect>

Level 2 (grid_row=2, intermediate causes):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 2
[component_ref]: <CAUSE1, CAUSE2, ...>
[parent_ref]: <the EFFECT_ref this cause drives>
[sequence_order]: <left-to-right position>
[label_text]: <the intermediate cause>

Level 3 (grid_row=3, exactly one root cause):
[component_type]: tree_node
[layout_role]: node
[grid_row]: 3
[component_ref]: ROOT1
[parent_ref]: <one of the CAUSE_refs it drives>
[label_text]: <the single root cause>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.21  Spaghetti Diagram (Movement Path)  (Analyse phase tool)

- **Key:** `sixsigma|spaghetti_diagram`  -  metadata lines 1-2: `[spaghetti_diagram]` `[analyse]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Spaghetti Diagram (Movement Path)" (Analyse phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[spaghetti_diagram]
[analyse]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = spaghetti_diagram (movement/travel path mapping). 5-8 locations that a person, material, or information item visits in sequence within a workspace, plus the approximate distance travelled between consecutive locations. Supply ONLY the raw distances between consecutive stops - DO NOT calculate or state a total distance; the renderer sums it.

For EACH location, in visit order:
[component_type]: data_point
[layout_role]: node
[sequence_order]: <1..N, the actual visit order>
[label_text]: <location name, e.g. "Supply Room A">
[value_numeric]: <distance in metres from the PREVIOUS location to this one - use 0 for the first location>
[unit_label]: m

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.22  Pugh Decision Matrix  (Improve phase tool)

- **Key:** `sixsigma|pugh_matrix`  -  metadata lines 1-2: `[pugh_matrix]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Pugh Decision Matrix" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[pugh_matrix]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = pugh_matrix. A grid of criteria (rows) x candidate concepts (columns), with the first concept column always being the "Baseline" the others are scored against. Supply ONLY the individual better/worse/same symbols per cell - DO NOT calculate or state column totals. The renderer sums each concept column itself (+1 per "+", -1 per "-", 0 per "S").

Header row (grid_row = 1, one block per concept column including Baseline):
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: <1=Baseline, 2..N=other concepts>
[label_text]: <concept name, column 1 must be "Baseline">

Criteria rows (grid_row = 2..M, one block per criterion per concept column):
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <2..M>
[grid_col]: <1..N>
[label_text]: <the criterion name IF grid_col = 1, else "N/A">
[sub_text]: <"+" (better than baseline) | "-" (worse) | "S" (same); ALWAYS "S" for the Baseline column itself>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.23  DOE Factorial Design Table  (Improve phase tool)

- **Key:** `sixsigma|doe_table`  -  metadata lines 1-2: `[doe_table]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "DOE Factorial Design Table" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[doe_table]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = doe_table. A factorial design matrix: rows = experimental runs, columns = factors plus a final Response column. Header row first, then one row per run.

Header row (grid_row = 1):
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: <1..N>
[label_text]: <factor name, or "Response" for the last column>

Run rows (grid_row = 2..M+1):
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <2..M+1>
[grid_col]: <1..N>
[label_text]: <this run's level for that factor, e.g. "Low"/"High" or a number; for the Response column, the observed result>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.24  5S Workplace Organisation  (Improve phase tool)

- **Key:** `sixsigma|five_s`  -  metadata lines 1-2: `[five_s]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "5S Workplace Organisation" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[five_s]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = five_s. Exactly 5 sequential stages in this FIXED order: Sort, Set in Order, Shine, Standardise, Sustain.

For EACH stage:
[component_type]: bullet_list_item
[layout_role]: list_item
[sequence_order]: <1=Sort, 2=Set in Order, 3=Shine, 4=Standardise, 5=Sustain>
[label_text]: <the stage name>
[sub_text]: <one-line definition of this stage>
[items_packed]: <specific action 1 for this request>|||SSITEM|||<specific action 2>
[color_hint]: <distinct accent per stage>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.25  Seven Deadly Wastes  (Improve phase tool)

- **Key:** `sixsigma|seven_wastes`  -  metadata lines 1-2: `[seven_wastes]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Seven Deadly Wastes" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[seven_wastes]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = seven_wastes (Lean Muda). Exactly 7 cells in a SINGLE ROW (1 row x 7 columns), in this FIXED order: Transport, Inventory, Motion, Waiting, Overproduction, Over-processing, Defects.

For EACH waste:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: <1..7, in the order given above>
[sequence_order]: <same as grid_col>
[label_text]: <the waste name exactly as given>
[items_packed]: <specific example of this waste for this topic>|||SSITEM|||<another example>
[color_hint]: <distinct accent, can repeat>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.26  Five Lean Principles  (Improve phase tool)

- **Key:** `sixsigma|five_lean_principles`  -  metadata lines 1-2: `[five_lean_principles]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Five Lean Principles" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[five_lean_principles]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = five_lean_principles. Exactly 5 boxes in this FIXED sequence: Value (identify what the customer values), Value Stream (map the steps that create it), Flow (make those steps flow without interruption), Pull (only produce what is pulled by demand), Perfection (pursue continuous improvement).

For EACH box:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1..5 in the order given above>
[label_text]: <principle name exactly as given>
[sub_text]: <what this principle means specifically for this topic>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.27  Poka-Yoke Devices (Error Proofing)  (Improve phase tool)

- **Key:** `sixsigma|poka_yoke_devices`  -  metadata lines 1-2: `[poka_yoke_devices]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Poka-Yoke Devices (Error Proofing)" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[poka_yoke_devices]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = poka_yoke_devices (error-proofing inventory). A table with header row 1: Prevention Devices (col=1), Detection Devices (col=2). Column 1 rows 2+ list 3-5 specific prevention mechanisms for this topic (devices that make the error physically impossible); column 2 rows 2+ list 3-5 specific detection mechanisms (devices that catch the error immediately after it happens).

Output one block per cell using its ACTUAL grid_row/grid_col position:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <actual row>
[grid_col]: <1 or 2>
[label_text]: <header text if row 1, else the specific device/mechanism>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.28  SMED (Single-Minute Exchange of Dies)  (Improve phase tool)

- **Key:** `sixsigma|smed_analysis`  -  metadata lines 1-2: `[smed_analysis]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "SMED (Single-Minute Exchange of Dies)" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[smed_analysis]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = smed_analysis (Single-Minute Exchange of Dies - changeover reduction). A table with header row 1: Activity (col=1), Classification (col=2, "Internal" if it requires the machine to be stopped or "External" if it can be done while running), Action (col=3, "Keep As Internal", "Convert to External", or "Eliminate"). 4-8 data rows, one per changeover activity for this topic.

Output one block per cell using its ACTUAL grid_row/grid_col position:
[component_type]: table_cell
[layout_role]: grid_cell
[grid_row]: <actual row>
[grid_col]: <1, 2, or 3>
[label_text]: <header text if row 1, else the activity name / classification / action for that row>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.29  Chaku-Chaku Flow  (Improve phase tool)

- **Key:** `sixsigma|chaku_chaku_flow`  -  metadata lines 1-2: `[chaku_chaku_flow]` `[improve]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Chaku-Chaku Flow" (Improve phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[chaku_chaku_flow]
[improve]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = chaku_chaku_flow (one-operator, multi-station continuous flow line). 4-8 stations in sequence that a single operator moves through, loading and unloading parts.

For EACH station:
[component_type]: shape_rectangle
[layout_role]: node
[sequence_order]: <1..N, the station order the operator visits>
[label_text]: <station name/operation>
[sub_text]: <cycle time or specific task at this station for this topic>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.30  Control Chart (Individuals / X-bar / p)  (Control phase tool)

- **Key:** `sixsigma|control_chart`  -  metadata lines 1-2: `[control_chart]` `[control]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Control Chart (Individuals / X-bar / p)" (Control phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[control_chart]
[control]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = control_chart. Supply ONLY the raw sequence of sample/subgroup measurements in the order they were taken - DO NOT calculate or state a mean, center line, or control limits (UCL/LCL). The renderer computes the center line and +/-3-sigma limits itself from your raw values, exactly as a real control chart is built.

For EACH sample point (10-20 of them, a realistic-looking but plausible sequence for this scenario, not perfectly uniform):
[component_type]: data_point
[layout_role]: node
[sequence_order]: <1..N, the sample/time order>
[value_numeric]: <the raw measured value>
[metric_name]: <what is being measured, e.g. "Cycle time (minutes)">

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.31  Balanced Scorecard  (Control phase tool)

- **Key:** `sixsigma|balanced_scorecard`  -  metadata lines 1-2: `[balanced_scorecard]` `[control]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Balanced Scorecard" (Control phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[balanced_scorecard]
[control]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = balanced_scorecard. Exactly 4 quadrants in these FIXED positions: Financial (top_left), Customer (top_right), Internal Process (bottom_left), Learning & Growth (bottom_right).

For EACH quadrant:
[component_type]: region_quadrant
[layout_role]: quadrant_region
[quadrant_position]: <top_left=Financial|top_right=Customer|bottom_left=Internal Process|bottom_right=Learning & Growth>
[label_text]: <the perspective name, matching quadrant_position>
[items_packed]: <objective/metric 1 with a target>|||SSITEM|||<objective/metric 2 with a target>
[color_hint]: <distinct accent per quadrant>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.32  Andon Status Board  (Control phase tool)

- **Key:** `sixsigma|andon_board`  -  metadata lines 1-2: `[andon_board]` `[control]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Andon Status Board" (Control phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[andon_board]
[control]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = andon_board (visual status signal board). 4-8 stations/lines in a single row, each with a current status.

For EACH station:
[component_type]: shape_rectangle
[layout_role]: grid_cell
[grid_row]: 1
[grid_col]: <1..N>
[sequence_order]: <same as grid_col>
[label_text]: <station/line name>
[sub_text]: <brief current status description specific to this topic>
[color_hint]: <"accent_green" for running normally, "accent_orange" for a minor issue/attention needed, "accent_red" for stopped/critical - vary these realistically, not all green>

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.33  Normal Distribution (Central Limit Theorem)  (Data Analysis phase tool)

- **Key:** `sixsigma|normal_distribution`  -  metadata lines 1-2: `[normal_distribution]` `[data_analysis]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Normal Distribution (Central Limit Theorem)" (Data Analysis phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[normal_distribution]
[data_analysis]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = normal_distribution (Central Limit Theorem illustration). Supply ONLY the raw mean and standard deviation - DO NOT calculate or describe the bell curve shape, percentages under each region, or draw the curve yourself in text; the renderer computes and draws the actual normal distribution curve from these two numbers.

Exactly one block:
[component_type]: data_point
[layout_role]: node
[value_numeric]: <the mean, a plain number>
[axis_min]: <the standard deviation, a plain positive number>
[metric_name]: <what is being measured, e.g. "Cycle time (minutes)">

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

### 3.34  Process Capability (Cp/Cpk)  (Data Analysis phase tool)

- **Key:** `sixsigma|process_capability`  -  metadata lines 1-2: `[process_capability]` `[data_analysis]`
- **Where:** Strategy & Analysis > Six Sigma > Generate
- **Paste the reply into:** Six Sigma > Bulk Import
- **Reply shape:** bracket-tag text, |||SSITEM|||
- **Placeholders:** `{{category}}`, `{{domain}}`, `{{topic}}`, `{{user_request}}`
- **Note:** Variant: `title=1` makes line 6 the exact title typed in the tab instead of one the model invents.

~~~text
You are a Lean Six Sigma Master Black Belt building a "Process Capability (Cp/Cpk)" (Data Analysis phase tool). Category: {{category}}. Domain: {{domain}}. Topic: {{topic}}.

The user's specific request: "{{user_request}}"

Populate the diagram with content genuinely specific to this request (not generic placeholder text) - reason about the actual process/problem described before writing labels, causes, and values.

You are generating the DATA for a Six Sigma diagram, not a picture. Output ONLY the metadata block below followed by bracket-tag component rows in the exact format specified - no markdown, no prose commentary, no code fences.

1. Start with EXACTLY 6 metadata lines, each on its own line, each containing ONLY the actual value wrapped in single square brackets - do NOT include a field name, label, or colon. Lines 1-5 are fixed by the user's selection and must be EXACTLY as given; line 6 is the diagram title as instructed below:
[process_capability]
[data_analysis]
[{{category}}]
[{{domain}}]
[{{topic}}]
[<invent a concise, specific title for this diagram based on the user request>]

2. Leave exactly ONE blank line after the metadata block. Then output the component blocks. Every component is its own block of "[field]: value" lines, separated by a single blank line from the next component. Do not skip a field - if genuinely not applicable, write "N/A".

CRITICAL: within [items_packed], separate multiple items with the EXACT literal token "|||SSITEM|||". NEVER use "|||SSITEM|||" anywhere else. If you need a normal separator inside real text, use a comma or a single hyphen instead.

CRITICAL: never perform derived arithmetic yourself (cumulative percentages, RPN products, control limits, Pugh column totals) even if it seems helpful - supply only the raw values the instructions below ask for. The renderer calculates every derived statistic itself so the numbers are always correct.

DIAGRAM_TYPE = process_capability (Cp/Cpk analysis). Supply ONLY the raw process mean, standard deviation, and specification limits - DO NOT calculate Cp, Cpk, or a sigma level yourself; the renderer computes all of these from your four raw numbers, exactly as a real capability study does.

Exactly one block:
[component_type]: data_point
[layout_role]: node
[value_numeric]: <the process mean, a plain number>
[axis_min]: <the process standard deviation, a plain positive number>
[axis_max]: <the Upper Specification Limit (USL), a plain number>
[unit_label]: <the Lower Specification Limit (LSL), a plain number - reusing this text field to carry a 4th number since the schema has no dedicated LSL column>
[metric_name]: <what is being measured, specific to this topic, e.g. "Shaft diameter (mm)">

Title block:
[component_type]: title
[layout_role]: title
[label_text]: <diagram title>


Output format rules: one blank line between component blocks, no markdown headers, no numbering outside the bracket fields, every field present on every block ("N/A" rather than omitting a line).

Now generate the diagram, beginning with the 6 metadata lines.
~~~

---

## Part 4 - Technical Designs (all five kinds, algorithms, editor, compare, recommender) and the Studios: Market Matrix and Infographic Studio

Every request in this file is the **exact text the Atera Operations Hub sends to Claude**, rendered from the app's own
code (R 1.4.15 / Flutter 1.4.22) with each variable shown as `{{name}}`. Nothing here is paraphrased.

**To use one:** copy the block, replace every `{{placeholder}}` with real values (see the glossary in
the master guide at the top of this file), send it to the model, and paste the reply where the entry says.
**If you are a model asked to write instructions for another model, copy the block verbatim - do not summarise it.**
Summaries drop the small rules (field order, delimiter tokens, hard caps) that decide whether the app can read the reply.

### Contents

| # | What | Where in the app | Reply shape |
| --- | --- | --- | --- |
| 4.1 | Technical design - ml genai (full request as sent) | Technical Designs > Architectures & Patterns > ML / GenAI | strict plain text |
| 4.2 | Technical design - data processing (full request as sent) | Technical Designs > Architectures & Patterns > Data Processing | strict plain text |
| 4.3 | Technical design - software patterns (full request as sent) | Technical Designs > Architectures & Patterns > Software Patterns | strict plain text |
| 4.4 | Technical design - algorithms (full request as sent) | Technical Designs > Algorithms > Select, Generate and Visualise | strict plain text |
| 4.5 | Technical design - social dynamics (full request as sent) | Technical Designs > Social Dynamics > Influencing / Romantic / Business / Investors / Collaborators | strict plain text |
| 4.6 | Algorithm - explain, generate and visualise | Technical Designs > Algorithms > Select, Generate and Visualise | strict plain text |
| 4.7 | Technical design recommender | Technical Designs > Architectures & Patterns > Recommender | bracket-tag text |
| 4.8 | Modify an existing technical design | Technical Designs > Design Library & Editing > Design Editor | strict plain text |
| 4.9 | Compare two technical designs | Technical Designs > Design Library & Editing > Compare Designs | bracket-tag text |
| 4.10 | Market Matrix - call 1, plan (hierarchies computed from scores) | Technical Designs > Studios > Market Matrix | JSON |
| 4.11 | Market Matrix - call 1, plan (hierarchies authored by the model) | Technical Designs > Studios > Market Matrix | JSON |
| 4.12 | Market Matrix - call 2, cells WITH web research (one call per column) | Technical Designs > Studios > Market Matrix | JSON |
| 4.13 | Market Matrix - call 2, cells WITHOUT web research | Technical Designs > Studios > Market Matrix | JSON |
| 4.14 | Market Matrix - call 3, name the computed branches | Technical Designs > Studios > Market Matrix | JSON |
| 4.15 | Market Matrix - JSON rules appended to every matrix call | Technical Designs > Studios > Market Matrix | rules |
| 4.16 | Infographic Studio - call 1, plan the sections | Technical Designs > Studios > Infographic Studio | JSON |
| 4.17 | Infographic Studio - call 2, one DATA section WITH web research (example: stat_row) | Technical Designs > Studios > Infographic Studio | JSON |
| 4.18 | Infographic Studio - call 2, one DATA section WITHOUT web research | Technical Designs > Studios > Infographic Studio | JSON |
| 4.19 | Infographic Studio - call 3, all TEXT sections at once (example: steps) | Technical Designs > Studios > Infographic Studio | JSON |
| 4.20 | Infographic section type: stat_row | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.21 | Infographic section type: donut | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.22 | Infographic section type: bar_chart | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.23 | Infographic section type: ranking | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.24 | Infographic section type: pictogram | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.25 | Infographic section type: region_map | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.26 | Infographic section type: quote_cards | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.27 | Infographic section type: icon_row | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.28 | Infographic section type: steps | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.29 | Infographic section type: branch_tree | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.30 | Infographic section type: callout | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.31 | Infographic section type: flow | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.32 | Infographic section type: layers | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.33 | Infographic section type: radial_zones | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.34 | Infographic section type: requirements | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.35 | Infographic section type: compare_matrix | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.36 | Infographic section type: readiness | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.37 | Infographic section type: gauge_row | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.38 | Infographic section type: timeline | Technical Designs > Studios > Infographic Studio | JSON block |
| 4.39 | Infographic - evidence fields on every statistic | Technical Designs > Studios > Infographic Studio | rules |
| 4.40 | Infographic - JSON rules appended to every call | Technical Designs > Studios > Infographic Studio | rules |
| 4.41 | Infographic - the only icon names allowed | Technical Designs > Studios > Infographic Studio | rules |
| 4.42 | Infographic - section types and what they draw | Technical Designs > Studios > Infographic Studio | rules |
| 4.43 | Infographic - maximum items per section type | Technical Designs > Studios > Infographic Studio | rules |

---

### 4.1  Technical design - ml genai (full request as sent)

- **Key:** `techdesign|ml_genai`
- **Where:** Technical Designs > Architectures & Patterns > ML / GenAI
- **Paste the reply into:** Technical Designs > Bulk Import
- **Reply shape:** strict plain text
- **Placeholders:** `{{design label}}`, `{{design_type}}`, `{{guidance}}`
- **Note:** The complete request as the app sends it, at the standard size. The size chosen in the tab changes ONE line of the OUTPUT FORMAT block and nothing else (library keys `td_fmt|ml_genai|1..3`): size 1 (compact): "Then 8-10 components as blocks, each starting with a line containing only @component:"; size 2 (standard): "Then 12-16 components as blocks, each starting with a line containing only @component:"; size 3 (large): "Then 16-22 components as blocks, each starting with a line containing only @component:".

~~~text
You are a principal engineer documenting a technical design for a diagramming tool. You output DATA only: the tool computes the layout and draws the boxes and arrows itself, so never describe positions or coordinates.

Design to document: {{design label}} (Machine Learning / GenAI Architectures)

STRUCTURE GUIDANCE (adapt it to the use case; keep the spirit and the key entities):{{guidance}}

RULES: every connection must use component ids that exist; every component must appear in at least one connection; the diagram must be complete and correct for this design, with specific labels instead of generic placeholders; never invent URLs.

OUTPUT FORMAT (plain text, no markdown, no code fences, no commentary). Header lines first, then blocks. Every value is on ONE line. Never use square brackets, double quotes, backslashes or the dollar sign in any value.

design_group: ml_genai
design_type: {{design_type}}
title: <specific title for this design>
variant: <short variant name, or N/A>
summary: <2-4 sentences explaining what this design is and the problem it solves>
when_to_use: <1-3 sentences>
when_not_to_use: <1-3 sentences>
complexity: <Low|Medium|High>
tags: <comma separated tags>

Then 12-16 components as blocks, each starting with a line containing only @component:
@component
id: <C1, C2, C3 ... unique>
label: <short name, max 5 words>
lane: <the swimlane (column) this component sits in, left to right>
kind: <one of: actor, service, process, store, queue, model, gateway, cache, external, monitor>
description: <1-2 sentences: what it is and its responsibility>
technologies: <2-4 example products or technologies, comma separated>

Then the connections, each a block starting with @connection:
@connection
from: <component id>
to: <component id>
label: <2-4 words describing what flows or what the relationship means>
type: <one of: data, control, event, feedback>
Edge semantics: data = data or payload flows from -> to; control = triggers, orchestrates or configures; event = asynchronous event or message; feedback = a loop that returns to an EARLIER stage (retraining, replay, reflection, user feedback).

Then 5-9 numbered flow steps, each a block starting with @step:
@step
order: <1, 2, 3 ...>
text: <one sentence describing what happens at this step>
components: <comma separated component ids involved in this step>

Then 4-8 trade-offs, each a block starting with @tradeoff:
@tradeoff
kind: <pro|con|risk|cost|scaling>
text: <one sentence>

Then 2-5 references, each a block starting with @reference:
@reference
title: <real book, paper or documentation title>
author: <author or organisation, or N/A>
url: <only a URL you are certain exists, otherwise N/A>

Begin now with the header lines.
~~~

### 4.2  Technical design - data processing (full request as sent)

- **Key:** `techdesign|data_processing`
- **Where:** Technical Designs > Architectures & Patterns > Data Processing
- **Paste the reply into:** Technical Designs > Bulk Import
- **Reply shape:** strict plain text
- **Placeholders:** `{{design label}}`, `{{design_type}}`, `{{guidance}}`
- **Note:** The complete request as the app sends it, at the standard size. The size chosen in the tab changes ONE line of the OUTPUT FORMAT block and nothing else (library keys `td_fmt|data_processing|1..3`): size 1 (compact): "Then 8-10 components as blocks, each starting with a line containing only @component:"; size 2 (standard): "Then 12-16 components as blocks, each starting with a line containing only @component:"; size 3 (large): "Then 16-22 components as blocks, each starting with a line containing only @component:".

~~~text
You are a principal engineer documenting a technical design for a diagramming tool. You output DATA only: the tool computes the layout and draws the boxes and arrows itself, so never describe positions or coordinates.

Design to document: {{design label}} (Data Processing Architectures)

STRUCTURE GUIDANCE (adapt it to the use case; keep the spirit and the key entities):{{guidance}}

RULES: every connection must use component ids that exist; every component must appear in at least one connection; the diagram must be complete and correct for this design, with specific labels instead of generic placeholders; never invent URLs.

OUTPUT FORMAT (plain text, no markdown, no code fences, no commentary). Header lines first, then blocks. Every value is on ONE line. Never use square brackets, double quotes, backslashes or the dollar sign in any value.

design_group: data_processing
design_type: {{design_type}}
title: <specific title for this design>
variant: <short variant name, or N/A>
summary: <2-4 sentences explaining what this design is and the problem it solves>
when_to_use: <1-3 sentences>
when_not_to_use: <1-3 sentences>
complexity: <Low|Medium|High>
tags: <comma separated tags>

Then 12-16 components as blocks, each starting with a line containing only @component:
@component
id: <C1, C2, C3 ... unique>
label: <short name, max 5 words>
lane: <the swimlane (column) this component sits in, left to right>
kind: <one of: actor, service, process, store, queue, model, gateway, cache, external, monitor>
description: <1-2 sentences: what it is and its responsibility>
technologies: <2-4 example products or technologies, comma separated>

Then the connections, each a block starting with @connection:
@connection
from: <component id>
to: <component id>
label: <2-4 words describing what flows or what the relationship means>
type: <one of: data, control, event, feedback>
Edge semantics: data = data or payload flows from -> to; control = triggers, orchestrates or configures; event = asynchronous event or message; feedback = a loop that returns to an EARLIER stage (retraining, replay, reflection, user feedback).

Then 5-9 numbered flow steps, each a block starting with @step:
@step
order: <1, 2, 3 ...>
text: <one sentence describing what happens at this step>
components: <comma separated component ids involved in this step>

Then 4-8 trade-offs, each a block starting with @tradeoff:
@tradeoff
kind: <pro|con|risk|cost|scaling>
text: <one sentence>

Then 2-5 references, each a block starting with @reference:
@reference
title: <real book, paper or documentation title>
author: <author or organisation, or N/A>
url: <only a URL you are certain exists, otherwise N/A>

Begin now with the header lines.
~~~

### 4.3  Technical design - software patterns (full request as sent)

- **Key:** `techdesign|software_patterns`
- **Where:** Technical Designs > Architectures & Patterns > Software Patterns
- **Paste the reply into:** Technical Designs > Bulk Import
- **Reply shape:** strict plain text
- **Placeholders:** `{{design label}}`, `{{design_type}}`, `{{guidance}}`
- **Note:** The complete request as the app sends it, at the standard size. The size chosen in the tab changes ONE line of the OUTPUT FORMAT block and nothing else (library keys `td_fmt|software_patterns|1..3`): size 1 (compact): "Then 5-6 classes as blocks, each starting with a line containing only @component:"; size 2 (standard): "Then 6-8 classes as blocks, each starting with a line containing only @component:"; size 3 (large): "Then 8-10 classes as blocks, each starting with a line containing only @component:".

~~~text
You are a principal engineer documenting a technical design for a diagramming tool. You output DATA only: the tool computes the layout and draws the boxes and arrows itself, so never describe positions or coordinates.

Design to document: {{design label}} (Software Design Patterns)

STRUCTURE GUIDANCE (adapt it to the use case; keep the spirit and the key entities):{{guidance}}

RULES: every connection must use component ids that exist; every component must appear in at least one connection; the diagram must be complete and correct for this design, with specific labels instead of generic placeholders; never invent URLs.

OUTPUT FORMAT (plain text, no markdown, no code fences, no commentary). Header lines first, then blocks. Every value is on ONE line. Never use square brackets, double quotes, backslashes or the dollar sign in any value.

design_group: software_patterns
design_type: {{design_type}}
title: <specific title for this design>
variant: <short variant name, or N/A>
summary: <2-4 sentences explaining what this design is and the problem it solves>
when_to_use: <1-3 sentences>
when_not_to_use: <1-3 sentences>
complexity: <Low|Medium|High>
tags: <comma separated tags>

Then 6-8 classes as blocks, each starting with a line containing only @component:
@component
id: <C1, C2, C3 ... unique>
label: <short name, max 5 words>
lane: <the tier (row) this class sits in, top to bottom>
kind: <one of: class, abstract, interface, actor>
description: <1-2 sentences: what it is and its responsibility>
attributes: <semicolon separated, for example: - items: List; - name: String; N/A if none>
methods: <semicolon separated, for example: + notify(): void; + attach(o: Observer): void>

Then the connections, each a block starting with @connection:
@connection
from: <component id>
to: <component id>
label: <2-4 words describing what flows or what the relationship means>
type: <one of: inherit, implements, composition, aggregation, uses, creates, notifies>
Relationship semantics: inherit = class extends parent (from=child, to=parent); implements = from implements interface to; composition / aggregation = from is the WHOLE that owns or holds to; uses = from depends on to; creates = from instantiates to; notifies = from calls back to.

Then 5-9 numbered flow steps, each a block starting with @step:
@step
order: <1, 2, 3 ...>
text: <one sentence describing what happens at this step>
components: <comma separated component ids involved in this step>

Then 4-8 trade-offs, each a block starting with @tradeoff:
@tradeoff
kind: <pro|con|risk|cost|scaling>
text: <one sentence>

Then 2-5 references, each a block starting with @reference:
@reference
title: <real book, paper or documentation title>
author: <author or organisation, or N/A>
url: <only a URL you are certain exists, otherwise N/A>

Begin now with the header lines.
~~~

### 4.4  Technical design - algorithms (full request as sent)

- **Key:** `techdesign|algorithms`
- **Where:** Technical Designs > Algorithms > Select, Generate and Visualise
- **Paste the reply into:** Technical Designs > Bulk Import
- **Reply shape:** strict plain text
- **Placeholders:** `{{design label}}`, `{{design_type}}`, `{{guidance}}`
- **Note:** The complete request as the app sends it, at the standard size. The size chosen in the tab changes ONE line of the OUTPUT FORMAT block and nothing else (library keys `td_fmt|algorithms|1..3`): size 1 (compact): "Then 8-10 components as blocks, each starting with a line containing only @component:"; size 2 (standard): "Then 12-16 components as blocks, each starting with a line containing only @component:"; size 3 (large): "Then 16-22 components as blocks, each starting with a line containing only @component:".

~~~text
You are a principal engineer documenting a technical design for a diagramming tool. You output DATA only: the tool computes the layout and draws the boxes and arrows itself, so never describe positions or coordinates.

Design to document: {{design label}} (Algorithms (LeetCode / Meta interview))

STRUCTURE GUIDANCE (adapt it to the use case; keep the spirit and the key entities):{{guidance}}

RULES: every connection must use component ids that exist; every component must appear in at least one connection; the diagram must be complete and correct for this design, with specific labels instead of generic placeholders; never invent URLs.

OUTPUT FORMAT (plain text, no markdown, no code fences, no commentary). Header lines first, then blocks. Every value is on ONE line. Never use square brackets, double quotes, backslashes or the dollar sign in any value.

design_group: algorithms
design_type: {{design_type}}
title: <specific title for this design>
variant: <short variant name, or N/A>
summary: <2-4 sentences explaining what this design is and the problem it solves>
when_to_use: <1-3 sentences>
when_not_to_use: <1-3 sentences>
complexity: <Low|Medium|High>
tags: <comma separated tags>

Then 12-16 components as blocks, each starting with a line containing only @component:
@component
id: <C1, C2, C3 ... unique>
label: <short name, max 5 words>
lane: <the swimlane (column) this component sits in, left to right>
kind: <one of: actor, service, process, store, queue, model, gateway, cache, external, monitor>
description: <1-2 sentences: what it is and its responsibility>
technologies: <2-4 example products or technologies, comma separated>

Then the connections, each a block starting with @connection:
@connection
from: <component id>
to: <component id>
label: <2-4 words describing what flows or what the relationship means>
type: <one of: data, control, event, feedback>
Edge semantics: data = data or payload flows from -> to; control = triggers, orchestrates or configures; event = asynchronous event or message; feedback = a loop that returns to an EARLIER stage (retraining, replay, reflection, user feedback).

Then 5-9 numbered flow steps, each a block starting with @step:
@step
order: <1, 2, 3 ...>
text: <one sentence describing what happens at this step>
components: <comma separated component ids involved in this step>

Then 4-8 trade-offs, each a block starting with @tradeoff:
@tradeoff
kind: <pro|con|risk|cost|scaling>
text: <one sentence>

Then 2-5 references, each a block starting with @reference:
@reference
title: <real book, paper or documentation title>
author: <author or organisation, or N/A>
url: <only a URL you are certain exists, otherwise N/A>

Begin now with the header lines.
~~~

### 4.5  Technical design - social dynamics (full request as sent)

- **Key:** `techdesign|social_dynamics`
- **Where:** Technical Designs > Social Dynamics > Influencing / Romantic / Business / Investors / Collaborators
- **Paste the reply into:** Technical Designs > Bulk Import
- **Reply shape:** strict plain text
- **Placeholders:** `{{design label}}`, `{{design_type}}`, `{{guidance}}`
- **Note:** The complete request as the app sends it, at the standard size. The size chosen in the tab changes ONE line of the OUTPUT FORMAT block and nothing else (library keys `td_fmt|social_dynamics|1..3`): size 1 (compact): "Then 8-10 components as blocks, each starting with a line containing only @component:"; size 2 (standard): "Then 12-16 components as blocks, each starting with a line containing only @component:"; size 3 (large): "Then 16-22 components as blocks, each starting with a line containing only @component:".

~~~text
You are a principal engineer documenting a technical design for a diagramming tool. You output DATA only: the tool computes the layout and draws the boxes and arrows itself, so never describe positions or coordinates.

Design to document: {{design label}} (Social Dynamics Algorithms (Top 36))

STRUCTURE GUIDANCE (adapt it to the use case; keep the spirit and the key entities):{{guidance}}

RULES: every connection must use component ids that exist; every component must appear in at least one connection; the diagram must be complete and correct for this design, with specific labels instead of generic placeholders; never invent URLs.

OUTPUT FORMAT (plain text, no markdown, no code fences, no commentary). Header lines first, then blocks. Every value is on ONE line. Never use square brackets, double quotes, backslashes or the dollar sign in any value.

design_group: social_dynamics
design_type: {{design_type}}
title: <specific title for this design>
variant: <short variant name, or N/A>
summary: <2-4 sentences explaining what this design is and the problem it solves>
when_to_use: <1-3 sentences>
when_not_to_use: <1-3 sentences>
complexity: <Low|Medium|High>
tags: <comma separated tags>

Then 12-16 components as blocks, each starting with a line containing only @component:
@component
id: <C1, C2, C3 ... unique>
label: <short name, max 5 words>
lane: <the swimlane (column) this component sits in, left to right>
kind: <one of: actor, service, process, store, queue, model, gateway, cache, external, monitor>
description: <1-2 sentences: what it is and its responsibility>
technologies: <2-4 example products or technologies, comma separated>

Then the connections, each a block starting with @connection:
@connection
from: <component id>
to: <component id>
label: <2-4 words describing what flows or what the relationship means>
type: <one of: data, control, event, feedback>
Edge semantics: data = data or payload flows from -> to; control = triggers, orchestrates or configures; event = asynchronous event or message; feedback = a loop that returns to an EARLIER stage (retraining, replay, reflection, user feedback).

Then 5-9 numbered flow steps, each a block starting with @step:
@step
order: <1, 2, 3 ...>
text: <one sentence describing what happens at this step>
components: <comma separated component ids involved in this step>

Then 4-8 trade-offs, each a block starting with @tradeoff:
@tradeoff
kind: <pro|con|risk|cost|scaling>
text: <one sentence>

Then 2-5 references, each a block starting with @reference:
@reference
title: <real book, paper or documentation title>
author: <author or organisation, or N/A>
url: <only a URL you are certain exists, otherwise N/A>

Begin now with the header lines.
~~~

### 4.6  Algorithm - explain, generate and visualise

- **Key:** `algorithm`
- **Where:** Technical Designs > Algorithms > Select, Generate and Visualise
- **Paste the reply into:** automatic
- **Reply shape:** strict plain text
- **Placeholders:** `{{language}}`, `{{question}}`

~~~text
You are a principal engineer documenting a technical design for a diagramming tool. You output DATA only: the tool computes the layout and draws the boxes and arrows itself, so never describe positions or coordinates.

Design to document: the algorithm you recommend for the question below (Algorithms (LeetCode / Meta interview))
This is a custom design chosen by the user. Decide the most informative set of swimlanes and components yourself.

STRUCTURE GUIDANCE (adapt it to the use case; keep the spirit and the key entities):
DESIGN = an ALGORITHM / data-structure design for a coding or software-design interview question, drawn as a network of boxes.
Suggested lanes, left to right: "Input" (the problem input, actor or external); "Data Structures" (the structures the solution needs: hash map, stack, heap, queue, array, tree ... kind store, queue or cache); "Algorithm Steps" (each key step of the algorithm as a process box, in order); "Worked Example" (a SMALL concrete example network, 5-7 nodes with real values such as node 0, node 1 ... or array cells, kind process, and the edges showing how the algorithm walks over it); "Result" (the output and the complexity box, kind monitor, label Time and Space with the Big-O in the description).
Connections: data = values passed; control = decision or branch; event = push / pop / visit / enqueue; feedback = the loop that goes back to an earlier step.
Flow steps: a numbered TRACE of the algorithm on the worked example, one step per iteration, each naming the boxes involved.
Trade-offs: time complexity, space complexity, edge cases, common pitfalls, and the brute-force alternative (pro / con / risk / cost / scaling).
In the summary state the pattern, the key insight and the Big-O. In when_to_use give the signals in a problem statement that point to this pattern.

STEP 1 - CHOOSE: from the LeetCode topic groups below pick the ONE pattern that best solves the question (use the id given; if the best answer is a combination, use the main pattern as design_type and name the others in tags). If none fits, invent a short snake_case id.
- array_hashing | Arrays and Hashing | Hash map / hash set lookups to trade space for time: duplicates, two-sum, frequency counts, grouping anagrams, prefix sums.
- two_pointers | Two Pointers | Two indices moving through a sorted array or string: pair sums, palindromes, container with most water, partitioning in place.
- sliding_window | Sliding Window | A window that grows and shrinks over an array or string: longest substring without repeats, minimum window, max sum of size k.
- stack_monotonic | Stack and Monotonic Stack | A stack for matching, undo and next-greater problems: valid parentheses, daily temperatures, largest rectangle in histogram.
- binary_search | Binary Search | Halve the search space on a sorted or monotonic condition: search in rotated array, minimise the maximum, koko eating bananas.
- linked_list | Linked List | Pointer manipulation: reverse list, fast and slow pointers for cycles, merge lists, LRU cache with a doubly linked list.
- trees_dfs_bfs | Binary Trees (DFS / BFS) | Recursive depth-first traversals and level-order breadth-first traversal: depth, LCA, serialise, validate BST, right-side view.
- tries | Tries (Prefix Tree) | Prefix tree for word search, autocomplete and dictionary problems: implement trie, word search II, replace words.
- heap_priority_queue | Heap / Priority Queue | Top-K, k-way merge and streaming median with min-heaps and max-heaps: kth largest, merge k sorted lists, task scheduler.
- backtracking | Backtracking | Build candidates, recurse, undo the choice: subsets, permutations, combination sum, N-queens, word search.
- graph_traversal | Graphs: BFS / DFS / Connected Components | Grid and graph traversal: number of islands, clone graph, shortest path in an unweighted graph, rotting oranges.
- topological_sort | Topological Sort (Course Schedule) | Order tasks with dependencies in a directed acyclic graph using Kahn's algorithm or DFS: course schedule, alien dictionary.
- union_find | Union-Find (Disjoint Set) | Merge and query connected groups with path compression: redundant connection, accounts merge, number of provinces.
- dijkstra_shortest_path | Dijkstra / Shortest Path | Weighted shortest paths with a priority queue: network delay time, cheapest flights within k stops, path with minimum effort.
- minimum_spanning_tree | Minimum Spanning Tree (Kruskal / Prim) | Connect all nodes at minimum total weight: min cost to connect points, optimise water distribution.
- dp_1d | Dynamic Programming 1-D | A table over one index: climbing stairs, house robber, coin change, longest increasing subsequence, word break.
- dp_2d | Dynamic Programming 2-D | A grid or two-sequence table: unique paths, longest common subsequence, edit distance, knapsack, interleaving string.
- greedy | Greedy | Make the locally best choice and prove it is globally safe: jump game, gas station, partition labels, merge triplets.
- intervals | Intervals | Sort and sweep ranges: merge intervals, insert interval, meeting rooms II, minimum arrows to burst balloons.
- math_geometry | Math and Geometry | Matrix rotation, spiral order, number theory and cycle detection: rotate image, happy number, pow(x, n), multiply strings.
- bit_manipulation | Bit Manipulation | XOR tricks, masks and shifts: single number, counting bits, reverse bits, missing number, sum of two integers.
- design_cache_lru | Design: LRU / LFU Cache | Hash map plus doubly linked list for O(1) get and put with eviction; LFU adds frequency buckets.
- design_feed_ratelimiter | Design: News Feed, Rate Limiter, Top-K Stream | Data-structure design questions: merge k timelines with a heap, token bucket and sliding-window rate limiters, heavy hitters.
STEP 2 - DESIGN: document the chosen algorithm as the network of boxes described above. In the title name the question in a few words. In the summary begin with 'Recommended: <pattern name>.' then give the key insight, the Big-O time and space, and why the other obvious approaches are worse. Tags: the LeetCode topic group names involved, and 2-3 similar LeetCode problem names. Where code-level detail helps (methods, attributes), use {{language}} naming.


Use case / context to tailor the design to: INTERVIEW QUESTION (Meta software-design / algorithm interview): {{question}}

RULES: every connection must use component ids that exist; every component must appear in at least one connection; the diagram must be complete and correct for this design, with specific labels instead of generic placeholders; never invent URLs.

OUTPUT FORMAT (plain text, no markdown, no code fences, no commentary). Header lines first, then blocks. Every value is on ONE line. Never use square brackets, double quotes, backslashes or the dollar sign in any value.

design_group: algorithms
design_type: <snake_case id of the pattern you chose, taken from the list above when it fits>
title: <specific title for this design>
variant: <short variant name, or N/A>
summary: <2-4 sentences explaining what this design is and the problem it solves>
when_to_use: <1-3 sentences>
when_not_to_use: <1-3 sentences>
complexity: <Low|Medium|High>
tags: <comma separated tags>

Then 12-16 components as blocks, each starting with a line containing only @component:
@component
id: <C1, C2, C3 ... unique>
label: <short name, max 5 words>
lane: <the swimlane (column) this component sits in, left to right>
kind: <one of: actor, service, process, store, queue, model, gateway, cache, external, monitor>
description: <1-2 sentences: what it is and its responsibility>
technologies: <2-4 example products or technologies, comma separated>

Then the connections, each a block starting with @connection:
@connection
from: <component id>
to: <component id>
label: <2-4 words describing what flows or what the relationship means>
type: <one of: data, control, event, feedback>
Edge semantics: data = data or payload flows from -> to; control = triggers, orchestrates or configures; event = asynchronous event or message; feedback = a loop that returns to an EARLIER stage (retraining, replay, reflection, user feedback).

Then 5-9 numbered flow steps, each a block starting with @step:
@step
order: <1, 2, 3 ...>
text: <one sentence describing what happens at this step>
components: <comma separated component ids involved in this step>

Then 4-8 trade-offs, each a block starting with @tradeoff:
@tradeoff
kind: <pro|con|risk|cost|scaling>
text: <one sentence>

Then 2-5 references, each a block starting with @reference:
@reference
title: <real book, paper or documentation title>
author: <author or organisation, or N/A>
url: <only a URL you are certain exists, otherwise N/A>

Begin now with the header lines.
~~~

### 4.7  Technical design recommender

- **Key:** `td_recommend`
- **Where:** Technical Designs > Architectures & Patterns > Recommender
- **Paste the reply into:** shown as a list
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{constraints}}`, `{{n}}`, `{{problem}}`
- **Note:** The constraints paragraph appears only when constraints are entered (`constraints=0` removes it).

~~~text
You are a principal architect helping a team choose the right technical design for a problem.

CATALOG (choose ONLY from these; use the exact group and design_type values):
- group=ml_genai | design_type=rag | Retrieval-Augmented Generation (RAG)
- group=ml_genai | design_type=agentic_llm | Agentic / Tool-Using LLM System
- group=ml_genai | design_type=realtime_ml_pipeline | Real-Time ML Pipeline with Feature Store
- group=ml_genai | design_type=batch_ml_pipeline | Batch ML Pipeline (MLOps training and scoring)
- group=data_processing | design_type=lambda_architecture | Lambda Architecture
- group=data_processing | design_type=kappa_architecture | Kappa Architecture
- group=data_processing | design_type=medallion_lakehouse | Medallion Lakehouse (Bronze / Silver / Gold)
- group=data_processing | design_type=cdc_event_driven | Event-Driven / Change Data Capture Pipeline
- group=software_patterns | design_type=factory_pattern | Factory (Factory Method / Abstract Factory)
- group=software_patterns | design_type=strategy_pattern | Strategy
- group=software_patterns | design_type=observer_pattern | Observer (Publish / Subscribe)
- group=software_patterns | design_type=adapter_facade_pattern | Adapter and Facade

PROBLEM:
{{problem}}

CONSTRAINTS: {{constraints}}

Rank the {{n}} best-fitting designs. A recommendation may combine layers (for example a data architecture feeding an ML architecture), in which case list each separately with its own rank. Be honest: if a design fits only partly, say so.

OUTPUT FORMAT (plain text, no markdown, every value on ONE line, no square brackets or double quotes):
@recommendation
rank: <1, 2, 3>
design_group: <ml_genai|data_processing|software_patterns|algorithms>
design_type: <exact design_type from the catalog>
fit: <High|Medium|Low>
reasoning: <2-3 sentences on why it fits THIS problem>
drawbacks: <1-2 sentences on what to watch out for>
tailored_context: <1-2 sentences that restate the problem as a context for generating this design>

Begin now with the first @recommendation block.
~~~

### 4.8  Modify an existing technical design

- **Key:** `td_modify`
- **Where:** Technical Designs > Design Library & Editing > Design Editor
- **Paste the reply into:** automatic
- **Reply shape:** strict plain text
- **Placeholders:** `{{current_text}}`, `{{instruction}}`

~~~text
You are editing a technical design stored in a strict plain-text format. Apply the requested change and return the COMPLETE updated design.

CURRENT DESIGN:
{{current_text}}

REQUESTED CHANGE:
{{instruction}}

RULES: keep exactly the same format (header lines, then @component, @connection, @step, @tradeoff and @reference blocks, one value per line). Keep all existing ids stable; give new components new unique ids. Every connection must use existing component ids and every component must appear in at least one connection. Update flow steps, trade-offs and references when the change makes them wrong. Never use square brackets, double quotes, backslashes or the dollar sign. Output only the design text, no commentary and no code fences.
~~~

### 4.9  Compare two technical designs

- **Key:** `td_compare`
- **Where:** Technical Designs > Design Library & Editing > Compare Designs
- **Paste the reply into:** shown as an answer
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{focus}}`, `{{text_a}}`, `{{text_b}}`
- **Note:** The focus paragraph appears only when a focus is entered (`focus=0` removes it).

~~~text
You are a principal architect comparing two technical designs for a decision-maker.

DESIGN A:
{{text_a}}

DESIGN B:
{{text_b}}

FOCUS OF THE COMPARISON: {{focus}}

Write 6-9 comparison rows on dimensions that genuinely differentiate them (for example data freshness, operational complexity, cost profile, failure modes, team skills, scalability, typical use cases). Be specific to these two designs.

OUTPUT FORMAT (plain text, no markdown): one row per line exactly as
<dimension> | <what holds for design A> | <what holds for design B>
Each cell at most 25 words, no vertical bars inside cells. After the rows add one final line starting with
verdict: <2-3 sentences on when to prefer A, when B, and when to combine them>
~~~

### 4.10  Market Matrix - call 1, plan (hierarchies computed from scores)

- **Key:** `matrix_plan_computed`
- **Where:** Technical Designs > Studios > Market Matrix
- **Paste the reply into:** Data (editable JSON) box, then Re-Parse & Draw
- **Reply shape:** JSON
- **Placeholders:** `{{extra instructions}}`, `{{n_cols}}`, `{{n_rows}}`, `{{what to contrast}}`

~~~text
TASK: MATRIX_PLAN

Design a two-hierarchy evidence matrix for this request:
"{{what to contrast}}"

Extra instructions: {{extra instructions}}

ROWS = the main subjects (about {{n_rows}} items) with a CLASS each (4-7 classes). COLUMNS = the drivers / criteria they are compared against (about {{n_cols}} items) with a CATEGORY each (3-5 categories). Each cell will later hold a relevance score 0-100 backed by evidence from the web.

For EVERY column you must plan the evidence so that scores are computed by a fixed rule, not guessed:
  - metric_hint: a concrete, measurable and publicly documented quantity that shows how relevant this column is to a row (e.g. 'share of revenue from the segment', '5-year correlation of monthly returns', 'sensitivity of earnings to 1 USD move in oil price', 'percent of capex tied to AI infrastructure').
  - scoring_rule: an explicit rule turning that metric (or, when no number exists, qualitative evidence) into 0-100 (e.g. 'abs(correlation) x 100, rounded', 'revenue share in percent, capped at 100; qualitative: direct=70, indirect=40, weak=15').
Prefer metrics that a web search can actually find (company filings, central banks, statistics offices, index providers, exchanges, reputable research).

Do NOT output a hierarchy; it will be computed from the scores.

Return this JSON shape:
{"title": "...", "subtitle": "one sentence about what the matrix shows", "row_axis": "short name of the rows (e.g. Financial markets)", "col_axis": "short name of the columns (e.g. Economic and technology drivers)", "score_definition": "what 0 and 100 mean",
 "rows": [{"id": "nasdaq_100", "label": "Nasdaq 100", "class": "Equities"}, ...],
 "cols": [{"id": "oil_price", "label": "Oil price", "category": "Commodities", "metric_hint": "...", "scoring_rule": "..."}, ...]}

Output rules: respond with ONE JSON object and nothing else (no markdown fences, no commentary before or after). Use only ASCII characters inside strings (write 'and' instead of '&' is NOT required; plain quotes are escaped properly). Ids are lowercase letters, digits and underscores only.
~~~

### 4.11  Market Matrix - call 1, plan (hierarchies authored by the model)

- **Key:** `matrix_plan_authored`
- **Where:** Technical Designs > Studios > Market Matrix
- **Paste the reply into:** Data (editable JSON) box
- **Reply shape:** JSON
- **Placeholders:** `{{extra instructions}}`, `{{n_cols}}`, `{{n_rows}}`, `{{what to contrast}}`

~~~text
TASK: MATRIX_PLAN

Design a two-hierarchy evidence matrix for this request:
"{{what to contrast}}"

Extra instructions: {{extra instructions}}

ROWS = the main subjects (about {{n_rows}} items) with a CLASS each (4-7 classes). COLUMNS = the drivers / criteria they are compared against (about {{n_cols}} items) with a CATEGORY each (3-5 categories). Each cell will later hold a relevance score 0-100 backed by evidence from the web.

For EVERY column you must plan the evidence so that scores are computed by a fixed rule, not guessed:
  - metric_hint: a concrete, measurable and publicly documented quantity that shows how relevant this column is to a row (e.g. 'share of revenue from the segment', '5-year correlation of monthly returns', 'sensitivity of earnings to 1 USD move in oil price', 'percent of capex tied to AI infrastructure').
  - scoring_rule: an explicit rule turning that metric (or, when no number exists, qualitative evidence) into 0-100 (e.g. 'abs(correlation) x 100, rounded', 'revenue share in percent, capped at 100; qualitative: direct=70, indirect=40, weak=15').
Prefer metrics that a web search can actually find (company filings, central banks, statistics offices, index providers, exchanges, reputable research).

ALSO give an authored hierarchy for the rows (row_tree) and for the columns (col_tree): nested objects {"name": "cluster name", "children": [ ... ]} where leaves are the item ids as plain strings. Group items by meaning (3-4 levels deep), every item exactly once, names 2-4 words.

Return this JSON shape:
{"title": "...", "subtitle": "one sentence about what the matrix shows", "row_axis": "short name of the rows (e.g. Financial markets)", "col_axis": "short name of the columns (e.g. Economic and technology drivers)", "score_definition": "what 0 and 100 mean",
 "rows": [{"id": "nasdaq_100", "label": "Nasdaq 100", "class": "Equities"}, ...],
 "cols": [{"id": "oil_price", "label": "Oil price", "category": "Commodities", "metric_hint": "...", "scoring_rule": "..."}, ...],
 "row_tree": {...}, "col_tree": {...}}

Output rules: respond with ONE JSON object and nothing else (no markdown fences, no commentary before or after). Use only ASCII characters inside strings (write 'and' instead of '&' is NOT required; plain quotes are escaped properly). Ids are lowercase letters, digits and underscores only.
~~~

### 4.12  Market Matrix - call 2, cells WITH web research (one call per column)

- **Key:** `matrix_cells_web`
- **Where:** Technical Designs > Studios > Market Matrix
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{category}}`, `{{class}}`, `{{column label}}`, `{{metric_hint}}`, `{{row label A}}`, `{{row label B}}`, `{{score_definition}}`, `{{scoring_rule}}`, `{{subtitle}}`, `{{title}}`

~~~text
TASK: MATRIX_CELLS

Matrix: "{{title}}". {{subtitle}}
Score meaning: {{score_definition}}

ROWS:
  - row_a: {{row label A}} ({{class}})
  - row_b: {{row label B}} ({{class}})

COLUMN(S) TO FILL NOW:
  - col_x: {{column label}} ({{category}})
      metric_hint: {{metric_hint}}
      scoring_rule: {{scoring_rule}}

Produce one cell for EVERY (row, column) pair above (2 cells).

RESEARCH: use the web search tool (at most 4 searches in total) to find real, citable evidence for the metric of each column, preferring primary sources (filings, central banks, statistics offices, exchanges, index providers, peer-reviewed or reputable research). One good source frequently covers many rows.
EVIDENCE RULES (strict):
  1. confidence = "sourced" only if a retrieved page states the number or fact you used; "partial" if the page supports it only indirectly; otherwise "judgment" with NO sources. Never present a guess as sourced.
  2. For sourced/partial cells give: metric (what was measured), value (the figure with units), as_of (date or period), quote (a VERBATIM excerpt of at most 25 words copied from the page, not paraphrased), source_ids, and score computed with the column's scoring_rule.
  3. Only list sources whose URL you actually retrieved through the search tool. NEVER write a URL from memory.
  4. rationale: one short sentence saying how the value became the score (apply the scoring_rule consistently across the column).

Return ONE JSON object:
{"cells": [{"row": "row_id", "col": "col_id", "score": 0-100, "confidence": "sourced|partial|judgment", "metric": "", "value": "", "as_of": "", "quote": "", "source_ids": ["s1"], "rationale": ""}, ...],
 "sources": [{"id": "s1", "title": "page title", "publisher": "organisation", "url": "https://..."}]}

Output rules: respond with ONE JSON object and nothing else (no markdown fences, no commentary before or after). Use only ASCII characters inside strings (write 'and' instead of '&' is NOT required; plain quotes are escaped properly). Ids are lowercase letters, digits and underscores only.
~~~

### 4.13  Market Matrix - call 2, cells WITHOUT web research

- **Key:** `matrix_cells_knowledge`
- **Where:** Technical Designs > Studios > Market Matrix
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{category}}`, `{{class}}`, `{{column label}}`, `{{metric_hint}}`, `{{row label A}}`, `{{row label B}}`, `{{score_definition}}`, `{{scoring_rule}}`, `{{subtitle}}`, `{{title}}`

~~~text
TASK: MATRIX_CELLS

Matrix: "{{title}}". {{subtitle}}
Score meaning: {{score_definition}}

ROWS:
  - row_a: {{row label A}} ({{class}})
  - row_b: {{row label B}} ({{class}})

COLUMN(S) TO FILL NOW:
  - col_x: {{column label}} ({{category}})
      metric_hint: {{metric_hint}}
      scoring_rule: {{scoring_rule}}

Produce one cell for EVERY (row, column) pair above (2 cells).

NO WEB RESEARCH in this run: use your own knowledge, set confidence = "judgment" for EVERY cell, leave quote/metric/value/as_of empty and sources empty. rationale: one short sentence explaining the score.

Return ONE JSON object:
{"cells": [{"row": "row_id", "col": "col_id", "score": 0-100, "confidence": "sourced|partial|judgment", "metric": "", "value": "", "as_of": "", "quote": "", "source_ids": ["s1"], "rationale": ""}, ...],
 "sources": [{"id": "s1", "title": "page title", "publisher": "organisation", "url": "https://..."}]}

Output rules: respond with ONE JSON object and nothing else (no markdown fences, no commentary before or after). Use only ASCII characters inside strings (write 'and' instead of '&' is NOT required; plain quotes are escaped properly). Ids are lowercase letters, digits and underscores only.
~~~

### 4.14  Market Matrix - call 3, name the computed branches

- **Key:** `matrix_name_branches`
- **Where:** Technical Designs > Studios > Market Matrix
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{col_axis}}`, `{{row_axis}}`, `{{title}}`

~~~text
TASK: MATRIX_NAME_BRANCHES

Two hierarchies were computed (Ward clustering of score profiles) over a matrix titled "{{title}}".
Rows are: {{row_axis}}. Columns are: {{col_axis}}.

Give every cluster below a SHORT, specific name (2-4 words, max 28 characters) that says what the members have in common (for example 'Oil & energy', 'Rates & credit', 'AI & software'). The name must be true of ALL members listed. Higher clusters should have broader names; the biggest cluster can be 'All {{row_axis}}' / 'All {{col_axis}}'.

ROW CLUSTERS (key: members):
R1: row_a, row_b

COLUMN CLUSTERS (key: members):
C1: col_x

Return ONLY one JSON object, no prose, no markdown fences:
{"row_clusters": {"R1": "name", ...}, "col_clusters": {"C1": "name", ...}}
~~~

### 4.15  Market Matrix - JSON rules appended to every matrix call

- **Key:** `matrix_schema_note`
- **Where:** Technical Designs > Studios > Market Matrix
- **Paste the reply into:** -
- **Reply shape:** rules
- **Placeholders:** none

~~~text
Output rules: respond with ONE JSON object and nothing else (no markdown fences, no commentary before or after). Use only ASCII characters inside strings (write 'and' instead of '&' is NOT required; plain quotes are escaped properly). Ids are lowercase letters, digits and underscores only.
~~~

### 4.16  Infographic Studio - call 1, plan the sections

- **Key:** `ig_plan`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{extra}}`, `{{n_sections}}`, `{{theme}}`, `{{topic}}`
- **Note:** Identical for poster, slides and dashboard: the format is applied when the plan is drawn, not in this request.

~~~text
TASK: INFOGRAPHIC_PLAN

Plan a rich, visual infographic poster about:
"{{topic}}"

Extra instructions: {{extra}}

The infographic is a sequence of SECTIONS. Each section uses exactly one block type from this list (use only these):
  - stat_row: Big numbers (with progress bars)
  - donut: Donut chart
  - bar_chart: Bar or pencil chart
  - ranking: Ranking bars
  - pictogram: People pictogram
  - region_map: Region tile map
  - quote_cards: Quote cards
  - compare_matrix: Comparison matrix (rating balls)
  - icon_row: Icon row
  - steps: Steps / timeline
  - branch_tree: Branching tree (pros and cons)
  - callout: Big callout
  - flow: Pipeline / flow diagram
  - layers: Architecture layers
  - radial_zones: Zones diagram (sensors, threats, protected site)
  - requirements: Requirements table (must-have -> how met)
  - readiness: Readiness scale vs threshold (TRL)
  - gauge_row: Gauges with targets
  - timeline: Timeline / roadmap

Plan about {{n_sections}} sections with a clear story: hook, what it is, the numbers, the voices or views, the trade-offs, what to do. Mix block types (avoid repeating one type more than twice). Put the types that carry statistics where the numbers matter. For each section's "brief", list the exact facts, figures, labels and placeholders it must show, COPYING the relevant applicant facts word for word, because the writer of that section sees only the brief.

Return JSON: {"title": "max 8 words", "subtitle": "one sentence", "kicker": "2-4 word label above the title", "hero_icons": [up to 3 icon names], "theme": "{{theme}}", "sections": [{"id": "s1", "type": "block type", "heading": "max 5 words", "intro": "one sentence", "brief": "what this section must show, including which facts or figures are needed"}, ...]}

Icon names you may use: user, users, globe, chart_up, chart_bar, chart_pie, dollar, coin, bank, lightbulb, shield, lock, heart, pulse, medical, star, clock, hourglass, calendar, cloud, database, server, chip, phone, laptop, wifi, network, mail, building, factory, home, briefcase, graduation, book, leaf, droplet, bolt, sun, gear, search, eye, target, compass, flag, pin, trophy, check, cross, plus, minus, warning, scale, cart, car, truck, plane, drone, camera, radar, robot, thermal, bell, antenna, tower, wall, brain, route, layers, handshake.
Respond with ONE JSON object and nothing else (no markdown fences, no commentary). Plain ASCII text in strings. Keep every text short: the layout is fixed and long text is cut off.
~~~

### 4.17  Infographic Studio - call 2, one DATA section WITH web research (example: stat_row)

- **Key:** `ig_data_web`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{brief}}`, `{{heading}}`, `{{poster title}}`, `{{subtitle}}`
- **Note:** Sent once per data section. The "Block format" line is replaced by that section type's schema, listed below.

~~~text
TASK: INFOGRAPHIC_DATA

Poster: "{{poster title}}" - {{subtitle}}
Fill this section: id=s1, type=stat_row, heading="{{heading}}"
Its brief: {{brief}}

Block format:
stat_row: {"id","type":"stat_row","heading","intro","items":[{"value":"53%","label":"short label","note":"one short sentence","bar":53 (0-100, optional),"icon":"icon_name (optional)", + evidence fields}]}  (2 to 4 items; value is the text shown, e.g. "53%", "$1.2T", "4.1M")
Evidence fields on every statistic item: "confidence" ("sourced"|"partial"|"judgment"), "metric" (what was measured), "as_of" (date or period), "quote" (VERBATIM excerpt of at most 25 words copied from the page), "source_ids" (["s1"]). A figure that comes from the APPLICANT FACTS (not the web) uses "confidence":"applicant" with no source.

RESEARCH: use the web search tool (at most 4 searches) to find REAL figures from credible sources (statistics offices, central banks, agencies, company filings, reputable research). Rules:
  1. confidence="sourced" only when a retrieved page states the figure; "partial" when it supports it indirectly; otherwise "judgment" with no sources. Never present a guess as sourced.
  2. For sourced/partial items fill metric, as_of, quote (verbatim, max 25 words, copied from the page) and source_ids.
  3. Only list sources whose URL you actually retrieved with the tool. NEVER write a URL from memory.

Return JSON: {"section": {the block}, "sources": [{"id": "s1", "title": "page title", "publisher": "organisation", "url": "https://..."}]}
Icon names you may use: user, users, globe, chart_up, chart_bar, chart_pie, dollar, coin, bank, lightbulb, shield, lock, heart, pulse, medical, star, clock, hourglass, calendar, cloud, database, server, chip, phone, laptop, wifi, network, mail, building, factory, home, briefcase, graduation, book, leaf, droplet, bolt, sun, gear, search, eye, target, compass, flag, pin, trophy, check, cross, plus, minus, warning, scale, cart, car, truck, plane, drone, camera, radar, robot, thermal, bell, antenna, tower, wall, brain, route, layers, handshake.
Respond with ONE JSON object and nothing else (no markdown fences, no commentary). Plain ASCII text in strings. Keep every text short: the layout is fixed and long text is cut off.
~~~

### 4.18  Infographic Studio - call 2, one DATA section WITHOUT web research

- **Key:** `ig_data_knowledge`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{brief}}`, `{{heading}}`, `{{poster title}}`, `{{subtitle}}`

~~~text
TASK: INFOGRAPHIC_DATA

Poster: "{{poster title}}" - {{subtitle}}
Fill this section: id=s1, type=stat_row, heading="{{heading}}"
Its brief: {{brief}}

Block format:
stat_row: {"id","type":"stat_row","heading","intro","items":[{"value":"53%","label":"short label","note":"one short sentence","bar":53 (0-100, optional),"icon":"icon_name (optional)", + evidence fields}]}  (2 to 4 items; value is the text shown, e.g. "53%", "$1.2T", "4.1M")
Evidence fields on every statistic item: "confidence" ("sourced"|"partial"|"judgment"), "metric" (what was measured), "as_of" (date or period), "quote" (VERBATIM excerpt of at most 25 words copied from the page), "source_ids" (["s1"]). A figure that comes from the APPLICANT FACTS (not the web) uses "confidence":"applicant" with no source.

NO WEB RESEARCH in this run: use your own knowledge, set confidence="judgment" for every item, leave quote/metric/as_of empty and sources empty.

Return JSON: {"section": {the block}, "sources": []}
Icon names you may use: user, users, globe, chart_up, chart_bar, chart_pie, dollar, coin, bank, lightbulb, shield, lock, heart, pulse, medical, star, clock, hourglass, calendar, cloud, database, server, chip, phone, laptop, wifi, network, mail, building, factory, home, briefcase, graduation, book, leaf, droplet, bolt, sun, gear, search, eye, target, compass, flag, pin, trophy, check, cross, plus, minus, warning, scale, cart, car, truck, plane, drone, camera, radar, robot, thermal, bell, antenna, tower, wall, brain, route, layers, handshake.
Respond with ONE JSON object and nothing else (no markdown fences, no commentary). Plain ASCII text in strings. Keep every text short: the layout is fixed and long text is cut off.
~~~

### 4.19  Infographic Studio - call 3, all TEXT sections at once (example: steps)

- **Key:** `ig_content`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{brief}}`, `{{heading}}`, `{{poster title}}`, `{{subtitle}}`
- **Note:** One "- id=..., type=..." entry per text section, each with its own schema from the list below.

~~~text
TASK: INFOGRAPHIC_CONTENT

Poster: "{{poster title}}" - {{subtitle}}
Write the content of these sections (keep the ids, types and headings given):
- id=s2, type=steps, heading="{{heading}}"
  brief: {{brief}}
  format: steps: {"id","type":"steps","heading","intro","items":[{"label":"1-2 words","text":"one short sentence"}]}  (3 to 6 items, in order)

Return JSON: {"sections": [ one block per section above, in the same order ]}
Icon names you may use: user, users, globe, chart_up, chart_bar, chart_pie, dollar, coin, bank, lightbulb, shield, lock, heart, pulse, medical, star, clock, hourglass, calendar, cloud, database, server, chip, phone, laptop, wifi, network, mail, building, factory, home, briefcase, graduation, book, leaf, droplet, bolt, sun, gear, search, eye, target, compass, flag, pin, trophy, check, cross, plus, minus, warning, scale, cart, car, truck, plane, drone, camera, radar, robot, thermal, bell, antenna, tower, wall, brain, route, layers, handshake.
Respond with ONE JSON object and nothing else (no markdown fences, no commentary). Plain ASCII text in strings. Keep every text short: the layout is fixed and long text is cut off.
~~~

### 4.20  Infographic section type: stat_row

- **Key:** `ig_schema|stat_row`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
stat_row: {"id","type":"stat_row","heading","intro","items":[{"value":"53%","label":"short label","note":"one short sentence","bar":53 (0-100, optional),"icon":"icon_name (optional)", + evidence fields}]}  (2 to 4 items; value is the text shown, e.g. "53%", "$1.2T", "4.1M")
~~~

### 4.21  Infographic section type: donut

- **Key:** `ig_schema|donut`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
donut: {"id","type":"donut","heading","intro","center_value":"100","center_label":"percent of ...","items":[{"label","value":number, + evidence fields}]}  (3 to 6 items that add up to a whole)
~~~

### 4.22  Infographic section type: bar_chart

- **Key:** `ig_schema|bar_chart`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
bar_chart: {"id","type":"bar_chart","style":"bars" or "pencils","heading","intro","items":[{"label","value":number,"display":"72%" (text shown above the bar), + evidence fields}]}  (3 to 6 items; "pencils" suits 3-5 items)
~~~

### 4.23  Infographic section type: ranking

- **Key:** `ig_schema|ranking`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
ranking: {"id","type":"ranking","heading","intro","items":[{"label","value":number,"display":"text shown at the bar end", + evidence fields}]}  (4 to 8 items, sorted high to low)
~~~

### 4.24  Infographic section type: pictogram

- **Key:** `ig_schema|pictogram`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
pictogram: {"id","type":"pictogram","heading","intro","items":[{"label","value":number 0-100 (percent; rounded to tenths of 10 people icons),"icon":"user","display":"53%", + evidence fields}]}  (2 to 4 items)
~~~

### 4.25  Infographic section type: region_map

- **Key:** `ig_schema|region_map`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
region_map: {"id","type":"region_map","heading","intro","items":[{"region":"north_america|south_america|europe|africa|middle_east|asia|oceania","value":number,"display":"text", + evidence fields}]}  (3 to 7 regions)
~~~

### 4.26  Infographic section type: quote_cards

- **Key:** `ig_schema|quote_cards`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
quote_cards: {"id","type":"quote_cards","heading","intro","items":[{"quote":"text","attribution":"who said it or where it was published", + evidence fields}]}  (2 to 4 items)
~~~

### 4.27  Infographic section type: icon_row

- **Key:** `ig_schema|icon_row`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
icon_row: {"id","type":"icon_row","heading","intro","items":[{"icon":"icon_name","label":"2-3 words","text":"one short sentence"}]}  (3 to 6 items)
~~~

### 4.28  Infographic section type: steps

- **Key:** `ig_schema|steps`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
steps: {"id","type":"steps","heading","intro","items":[{"label":"1-2 words","text":"one short sentence"}]}  (3 to 6 items, in order)
~~~

### 4.29  Infographic section type: branch_tree

- **Key:** `ig_schema|branch_tree`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
branch_tree: {"id","type":"branch_tree","heading","intro","root":"the question being weighed","left":{"label":"Positives","icon":"plus","items":[{"icon":"icon_name","text":"one sentence"}]},"right":{"label":"Negatives","icon":"minus","items":[{"icon":"icon_name","text":"one sentence"}]}}  (2 to 4 items per side)
~~~

### 4.30  Infographic section type: callout

- **Key:** `ig_schema|callout`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
callout: {"id","type":"callout","heading":"","intro":"","icon":"icon_name","text":"one memorable sentence, max 22 words"}
~~~

### 4.31  Infographic section type: flow

- **Key:** `ig_schema|flow`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
flow: {"id","type":"flow","heading","intro","items":[{"icon":"icon_name","label":"1-3 words","text":"short phrase, max 90 characters","tag":"" or "target" or "insert" or "estimate"}]}  (3 to 7 nodes, in order, drawn as boxes joined by arrows; e.g. a processing pipeline)
~~~

### 4.32  Infographic section type: layers

- **Key:** `ig_schema|layers`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
layers: {"id","type":"layers","heading","intro","items":[{"icon":"icon_name","label":"tier name, 1-3 words","text":"one short line (optional)","chips":["short item","short item", ... up to 6, max 28 characters each],"tag":""}]}  (2 to 5 tiers from top to bottom, e.g. sensing / edge compute / communications / user interface)
~~~

### 4.33  Infographic section type: radial_zones

- **Key:** `ig_schema|radial_zones`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
radial_zones: {"id","type":"radial_zones","heading","intro","center":"protected asset, max 24 chars","center_icon":"icon_name","zones":[{"label":"zone name","text":"what happens here, max 90 chars (may state a target range, marked with tag target)","tag":""}] (2 to 4 zones listed from the OUTERMOST to the innermost),"nodes":[{"label":"max 20 chars","angle":0-359 (0 = top, clockwise),"zone":1-4 (1 = outermost),"icon":"camera"}] (up to 6 sensor nodes),"threats":[{"label":"Drone 1","angle":0-359,"zone":1,"icon":"drone"}] (up to 3)}
~~~

### 4.34  Infographic section type: requirements

- **Key:** `ig_schema|requirements`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
requirements: {"id","type":"requirements","heading","intro","items":[{"label":"the requirement, max 6 words","text":"how the design meets it, max 110 characters","status":"met" or "partial" or "planned" or "gap","tag":""}]}  (3 to 8 rows; one per must-have; be honest: use partial, planned or gap where that is the truth)
~~~

### 4.35  Infographic section type: compare_matrix

- **Key:** `ig_schema|compare_matrix`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
compare_matrix: {"id","type":"compare_matrix","heading","intro","columns":[{"label":"option name, max 24 chars","icon":"icon_name","ours":true for the applicant's own option (exactly one)}] (2 to 4 columns),"items":[{"label":"criterion, max 8 words","cells":[{"score":0-4 (0 = weak, 4 = strong),"text":"max 24 chars (optional)"}, ... one cell per column in column order],"note":"", + evidence fields}]}  (3 to 8 criteria. BE HONEST: the applicant must NOT win every row; rate competitors fairly. Evidence fields describe the claims about the OTHER options.)
~~~

### 4.36  Infographic section type: readiness

- **Key:** `ig_schema|readiness`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
readiness: {"id","type":"readiness","heading","intro","unit":"TRL","scale_max":9,"threshold":6,"threshold_label":"TRL 6 required","items":[{"label":"component, max 5 words","value":number on the scale,"text":"one short line on the evidence, max 70 chars","tag":"estimate" (when you are proposing the level yourself) or "insert" (when the applicant has not provided it; then value must be omitted),"confidence":"applicant" (only if the level was stated in the applicant facts) or "judgment"}]}  (3 to 8 components)
~~~

### 4.37  Infographic section type: gauge_row

- **Key:** `ig_schema|gauge_row`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
gauge_row: {"id","type":"gauge_row","heading","intro","items":[{"label":"metric name, max 4 words","value":number,"max":number (scale top, e.g. 1 or 100),"display":"text shown, e.g. 0.87","target":number (optional),"note":"context, max 80 chars","tag":"" or "target" or "insert","confidence":"applicant" (value copied from the applicant facts) or "judgment"}]}  (2 to 4 gauges; for a placeholder use tag "insert" and omit value)
~~~

### 4.38  Infographic section type: timeline

- **Key:** `ig_schema|timeline`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** JSON block
- **Placeholders:** none

~~~text
timeline: {"id","type":"timeline","heading","intro","items":[{"date":"Feb 2027","label":"1-4 words","text":"one short line","state":"done" or "next" or "planned","icon":"icon_name","tag":""}]}  (3 to 7 milestones in date order; use only dates given in the applicant facts)
~~~

### 4.39  Infographic - evidence fields on every statistic

- **Key:** `ig_evidence_rules`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** rules
- **Placeholders:** none

~~~text
Evidence fields on every statistic item: "confidence" ("sourced"|"partial"|"judgment"), "metric" (what was measured), "as_of" (date or period), "quote" (VERBATIM excerpt of at most 25 words copied from the page), "source_ids" (["s1"]). A figure that comes from the APPLICANT FACTS (not the web) uses "confidence":"applicant" with no source.
~~~

### 4.40  Infographic - JSON rules appended to every call

- **Key:** `ig_json_note`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** rules
- **Placeholders:** none

~~~text
Respond with ONE JSON object and nothing else (no markdown fences, no commentary). Plain ASCII text in strings. Keep every text short: the layout is fixed and long text is cut off.
~~~

### 4.41  Infographic - the only icon names allowed

- **Key:** `ig_icon_names`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** rules
- **Placeholders:** none

~~~text
user, users, globe, chart_up, chart_bar, chart_pie, dollar, coin, bank, lightbulb, shield, lock, heart, pulse, medical, star, clock, hourglass, calendar, cloud, database, server, chip, phone, laptop, wifi, network, mail, building, factory, home, briefcase, graduation, book, leaf, droplet, bolt, sun, gear, search, eye, target, compass, flag, pin, trophy, check, cross, plus, minus, warning, scale, cart, car, truck, plane, drone, camera, radar, robot, thermal, bell, antenna, tower, wall, brain, route, layers, handshake
~~~

### 4.42  Infographic - section types and what they draw

- **Key:** `ig_type_labels`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** rules
- **Placeholders:** none

~~~text
stat_row = Big numbers (with progress bars)
donut = Donut chart
bar_chart = Bar or pencil chart
ranking = Ranking bars
pictogram = People pictogram
region_map = Region tile map
quote_cards = Quote cards
icon_row = Icon row
steps = Steps / timeline
branch_tree = Branching tree (pros and cons)
callout = Big callout
flow = Pipeline / flow diagram
layers = Architecture layers
radial_zones = Zones diagram (sensors, threats, protected site)
requirements = Requirements table (must-have -> how met)
compare_matrix = Comparison matrix (rating balls)
readiness = Readiness scale vs threshold (TRL)
gauge_row = Gauges with targets
timeline = Timeline / roadmap
~~~

### 4.43  Infographic - maximum items per section type

- **Key:** `ig_caps`
- **Where:** Technical Designs > Studios > Infographic Studio
- **Paste the reply into:** -
- **Reply shape:** rules
- **Placeholders:** none

~~~text
stat_row: max 4 items
donut: max 6 items
bar_chart: max 8 items
ranking: max 8 items
pictogram: max 4 items
region_map: max 8 items
quote_cards: max 4 items
icon_row: max 6 items
steps: max 6 items
flow: max 7 items
layers: max 5 items
requirements: max 8 items
compare_matrix: max 8 items
readiness: max 8 items
gauge_row: max 4 items
timeline: max 7 items
~~~

---

## Part 5 - Funding & Projects, Plans & Calendar, Health: Project Application diagrams, programmes, schedules, events, workouts, diet

Every request in this file is the **exact text the Atera Operations Hub sends to Claude**, rendered from the app's own
code (R 1.4.15 / Flutter 1.4.22) with each variable shown as `{{name}}`. Nothing here is paraphrased.

**To use one:** copy the block, replace every `{{placeholder}}` with real values (see the glossary in
the master guide at the top of this file), send it to the model, and paste the reply where the entry says.
**If you are a model asked to write instructions for another model, copy the block verbatim - do not summarise it.**
Summaries drop the small rules (field order, delimiter tokens, hard caps) that decide whether the app can read the reply.

### Contents

| # | What | Where in the app | Reply shape |
| --- | --- | --- | --- |
| 5.1 | Project Application - Claude diagram (SVG / HTML / Mermaid code) | Funding & Projects > Application: Diagrams > Claude Diagrams | code: SVG, HTML or Mermaid |
| 5.2 | Project Application - Diagram Generator (sent to ChatGPT, not Claude) | Funding & Projects > Application: Diagrams > Diagram Generator | code: SVG, HTML or Mermaid |
| 5.3 | Funding programmes - search | Funding & Projects > Funding: Find & Add > Find Programmes | bracket-tag text |
| 5.4 | Collaboration suggestion - analyse | Funding & Projects > Funding: Review > Collaboration Sync | JSON |
| 5.5 | Day plan - schedule | Plans & Calendar > Plan the Day > Generate Schedule | bracket-tag text |
| 5.6 | Day plan - preparation steps | Plans & Calendar > Day Preparation > Generate Prep Steps | bracket-tag text |
| 5.7 | Events - scan for events | Plans & Calendar > Find & Save Events > Scan Events | bracket-tag text |
| 5.8 | Events - read a Zoom schedule from screenshots | Plans & Calendar > Calendar & Invites > Zoom Schedule | JSON |
| 5.9 | Exercise - generate a workout | Health Tracker > Workouts > Generate Workout | bracket-tag text |
| 5.10 | Muscle programme - one training day | Health Tracker > Muscle Building > Programme | bracket-tag text |
| 5.11 | Diet - generate a day of meals | Health Tracker > Plan & Log > Generate Diet | bracket-tag text |

---

### 5.1  Project Application - Claude diagram (SVG / HTML / Mermaid code)

- **Key:** `pa_claude_diagrams`
- **Where:** Funding & Projects > Application: Diagrams > Claude Diagrams
- **Paste the reply into:** automatic (drawn from the code)
- **Reply shape:** code: SVG, HTML or Mermaid
- **Placeholders:** `{{Content}}`, `{{Section}}`, `{{claude_diagram_instructions}}`, `{{claude_diagram_output_format}}`, `{{claude_diagram_type_select}}`
- **Note:** Diagram types offered: flowchart, timeline, org_chart, mindmap, architecture, data_viz. Formats: svg, html, mermaid.

~~~text
Context:
{{Section}}: {{Content}}   <- one line per row of the loaded CSV, only when 'Include loaded context' is ticked

Generate a {{claude_diagram_type_select}} diagram as {{claude_diagram_output_format}} code based on: {{claude_diagram_instructions}}. Return ONLY the code, no explanations.
~~~

### 5.2  Project Application - Diagram Generator (sent to ChatGPT, not Claude)

- **Key:** `pa_diagram_generator`
- **Where:** Funding & Projects > Application: Diagrams > Diagram Generator
- **Paste the reply into:** automatic
- **Reply shape:** code: SVG, HTML or Mermaid
- **Placeholders:** `{{diagram_instructions}}`, `{{diagram_output_format}}`, `{{diagram_type_select}}`
- **Note:** Diagram types: flowchart, timeline, org_chart, mindmap, network, bar. Formats: svg, html, mermaid. This tab calls OpenAI.

~~~text
Generate a {{diagram_type_select}} diagram as {{diagram_output_format}} code based on: {{diagram_instructions}}. Return ONLY the code, no explanations.
~~~

### 5.3  Funding programmes - search

- **Key:** `programme_search`
- **Where:** Funding & Projects > Funding: Find & Add > Find Programmes
- **Paste the reply into:** Find Programmes > Bulk Import
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{category}}`, `{{country}}`, `{{focus}}`, `{{n}}`, `{{region}}`

~~~text
You are a research assistant specializing in startup/business funding programmes. Find up to {{n}} real, well-known {{category}} programmes relevant to {{region}}, {{country}}. Focus area: {{focus}}

CRITICAL ACCURACY RULES:
- Only include programmes you have genuine knowledge of. Do NOT invent fictional programmes.
- If you are not confident about a specific date, amount, or URL, say so explicitly in that field (e.g. "Check official site - exact deadline varies by year") rather than guessing a precise-looking but unverified value.
- Dates should be in the format YYYY-MM-DD when known and confident.

For EACH programme, output EXACTLY this format (no markdown, no extra commentary):

[programme_name]: Full official name of the programme
[category]: {{category}}
[country]: {{country}}
[city_region]: {{region}}
[amount_of_money]: Funding amount or range offered (e.g. "Up to EUR 2.5 million" or "Equity-free grant, USD 50,000")
[conditions]: Key eligibility conditions (company stage, sector, location requirements, etc.)
[key_sponsors]: Who funds/sponsors this programme
[key_organiser_profiles]: Names/roles of key people who run or represent the programme, if known
[areas_of_application]: Sectors or fields this programme applies to
[start_date_for_applying]: When applications open (YYYY-MM-DD if known, otherwise a description)
[deadline]: Application deadline (YYYY-MM-DD if known, otherwise a description, e.g. "Rolling basis")
[recommendations_for_applying]: Practical tips for a strong application
[verified_urls]: Official URL(s) for this programme, comma-separated. Only include URLs you are reasonably confident are correct.

Separate each programme with a blank line. Every field must be present for every programme (if something is genuinely unknown, write "Not confirmed - verify on official site").

Now find and list the programmes.
~~~

### 5.4  Collaboration suggestion - analyse

- **Key:** `collab_analysis`
- **Where:** Funding & Projects > Funding: Review > Collaboration Sync
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{amount}}`, `{{category}}`, `{{company_profile}}`, `{{country}}`, `{{created_by}}`, `{{deadline}}`, `{{description}}`, `{{funder}}`, `{{ideas}}`, `{{instructions}}`, `{{notes}}`, `{{title}}`, `{{topic}}`, `{{url}}`

~~~text
INSTRUCTIONS FROM OUR TEAM:
{{instructions}}

THE SUGGESTION (Funding programme, from {{created_by}}):
Title: {{title}}
Link for more information: {{url}}
Description: {{description}}
Ideas to work together: {{ideas}}
Funder: {{funder}}
Amount: {{amount}}
Deadline: {{deadline}}
Their classification: {{country}} / {{category}} / {{topic}}
Notes: {{notes}}

ABOUT US:
{{company_profile}}

Reply with this JSON:
{"title": "short title of the programme or idea",
 "summary": "three or four plain sentences",
 "classification": {"country": "", "category": "e.g. Grant, Accelerator, Collaboration, Competition", "topic": "main theme, e.g. Energy AI", "programme": "programme or idea name"},
 "tables": [ {"title": "table title", "columns": ["Column 1", "Column 2"], "rows": [["cell", "cell"]]} ]}
Use two to five tables, each with 2 to 6 columns and short cells (no line breaks inside cells). Always include a table of key facts (item, detail, source) and a table of next steps (step, who, by when). If a fact is not known, write 'not stated'. Do not invent figures.
~~~

### 5.5  Day plan - schedule

- **Key:** `day_schedule`
- **Where:** Plans & Calendar > Plan the Day > Generate Schedule
- **Paste the reply into:** Plans > Bulk Import
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{city}}`, `{{country}}`, `{{day_type}}`, `{{schedule_date}}`, `{{trip_details}}`

~~~text
You are an expert day-planning assistant. Plan an optimal, realistic schedule for a single day: {{schedule_date}} (day type: {{day_type}}) in {{city}}, {{country}} following this EXACT format:

0. WEATHER RESEARCH (do this FIRST, before planning):
   Use your web search tool to find the actual weather forecast for {{city}}, {{country}} on {{schedule_date}}. Note the expected conditions, temperature range, and precipitation chance. Then plan the day around it: prefer indoor locations or reschedule outdoor stops around any rain window, note what to wear/bring, and mention the forecast explicitly in the Summary row (see rule 5) and in the observations of any outdoor-relevant Location/Transport row. If you cannot find a specific forecast, say so honestly in the Summary row instead of inventing one (e.g. "Forecast not found for this date - plan is weather-agnostic").

Format Requirements:
1. Start with day metadata in brackets (5 lines):
[{{schedule_date}}]
[{{day_type}}]
[{{country}}]
[{{city}}]
[One-line trip context summarising the day]

2. Additional details from the user (places to visit, start point, end point, preferences):
{{trip_details}}

3. For each stop, alternate Location and Transport rows using this EXACT pattern:

For a Location row:
[row_type]: Location
[location_name]: Name of the place
[location_details]: Address and a short description of what it is
[opening_hours]: Opening hours for this day (or "N/A" if not applicable)
[recommended_time]: Arrival-departure time window and duration, e.g. "9:00 AM - 11:00 AM (2h 00m)"
[observations]: What to expect, what to look for, and any practical tips for this location. If this is an
outdoor or weather-sensitive stop, include a brief weather-driven tip here (e.g. "Forecast shows light rain
around 2pm - bring a jacket or move indoors earlier").

For a Transport row (between two locations):
[row_type]: Transport
[location_name]: Short label for the transport leg, e.g. "Metro Line 6 to Trocadero"
[location_details]: The specific route/line/mode and how to catch it
[opening_hours]: N/A
[recommended_time]: Expected travel time, e.g. "15 min"
[observations]: Practical indications for taking this transport (frequency, ticket type, which exit, etc.)

4. CRITICAL PLANNING RULES:
   - Sequence stops to MINIMISE total travel time and distance, respecting any specified start/end point
   - Respect the OPENING HOURS of each location - never schedule a visit outside stated hours
   - Use the weather forecast from step 0 to inform indoor/outdoor choices and timing (e.g. schedule
     outdoor activities before or after a forecasted rain window, not during it)
   - Every Location row is immediately followed by a Transport row to the NEXT location, except the very
     last location, which is followed directly by the Summary row
   - Produce a realistic number of stops for one day (typically 3-7 locations) - do not pad with filler

5. Close with EXACTLY ONE Summary row for the whole day:
[row_type]: Summary
[location_name]: Day Summary
[location_details]: One-line title summarising the day
[opening_hours]: N/A
[recommended_time]: Total time for the day, e.g. "Total: 7h 20m" (sum of all location + transport durations)
[observations]: Start with a one-sentence "Weather Forecast: ..." statement (conditions, temperature range, rain chance), then the rest of the day insights. Then add key insights - why the route is efficient, any risks, what to expect overall.

6. FORMATTING RULES:
   - Separate each row entry with ONE blank line
   - NO extra markdown, NO headers with #, NO entry numbers
   - Use the exact bracket format shown above; every field must be present on every row (use "N/A" if it
     truly does not apply - never omit the line)

Now generate the complete day schedule for {{schedule_date}} with ALL required fields for each row.
~~~

### 5.6  Day plan - preparation steps

- **Key:** `prep_steps`
- **Where:** Plans & Calendar > Day Preparation > Generate Prep Steps
- **Paste the reply into:** automatic
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{additional_context}}`, `{{category}}`, `{{location}}`, `{{plan_summary}}`, `{{schedule_date}}`, `{{schedule_text}}`

~~~text
You are an enthusiastic and motivational preparation coach. Help me prepare for {{schedule_date}}.

MY PLAN FOR THAT DAY:
{{plan_summary}}

SCHEDULE FOR THAT DAY:
{{schedule_text}}

Category: {{category}}. Location: {{location}}.
Additional details: {{additional_context}}

Generate EXACTLY 4 to 8 numbered preparation steps to help me be fully ready for this day. Each step must be:
- Specific and actionable
- Optimistic and energizing in tone, with an emoji
- One to two sentences, time-efficient to actually do
- Ordered logically (e.g. the night before, then the morning of)

Use power words like "powerful", "ready", "dominate", "excel", "accomplish". Make me WANT to follow these steps.

Output ONLY a numbered list, nothing else, in exactly this format:
1. [emoji] [Step text]
2. [emoji] [Step text]
... and so on for 4 to 8 steps total.
~~~

### 5.7  Events - scan for events

- **Key:** `events_scan`
- **Where:** Plans & Calendar > Find & Save Events > Scan Events
- **Paste the reply into:** Events > Bulk Import
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{category}}`, `{{city}}`, `{{country}}`, `{{date_from}}`, `{{date_to}}`, `{{extra requirements}}`, `{{subcategory}}`, `{{today}}`, `{{top_n}}`

~~~text
Use your web search tool to find {{top_n}} REAL, confirmed, publicly announced events in {{city}}, {{country}} between {{date_from}} to {{date_to}}.
Category: {{category}} / {{subcategory}}.
Extra requirements: {{extra requirements}}

IMPORTANT RULES:
- Only include events that are real and publicly announced. Do NOT invent or guess events.
- Search the web to verify each event exists and find its source URL.
- source_url must be the real event page URL. Search for it - do not write N/A.
- If you cannot find enough real events, return fewer than {{top_n}} rather than making events up.
- Do not include events you are not confident actually exist.

Output ONLY this block format. One blank line between events. No extra text before or after.

[city]: {{city}}
[country]: {{country}}
[scan_date]: {{today}}

[event_name]: event name
[organiser]: name or N/A
[category]: Music/Tech/Art/Food/Sports/Family/Business/Health/Film/Comedy/Other
[subcategory]: specific type
[event_date]: YYYY-MM-DD
[event_time]: HH:MM or All Day
[venue_name]: name
[address]: street address or N/A
[description]: 2-3 sentences about the event
[price_range]: Free or £10-£25 or N/A
[source_url]: the real verified URL of the event page - do NOT write N/A, search the web to find it
[latitude]: decimal degrees or N/A
[longitude]: decimal degrees or N/A
[ticket_url]: URL or N/A
[extra_info]: brief notes or N/A
~~~

### 5.8  Events - read a Zoom schedule from screenshots

- **Key:** `zoom_screenshot_read`
- **Where:** Plans & Calendar > Calendar & Invites > Zoom Schedule
- **Paste the reply into:** automatic
- **Reply shape:** JSON
- **Placeholders:** `{{default_tz}}`, `{{extra}}`, `{{today}}`

~~~text
You are reading a screenshot or photo of a Zoom meeting invitation. Extract the call details.

Today's date is {{today}}. If the image shows a date without a year, use the next occurrence of that date on or after today. Resolve words like 'tomorrow' or 'Friday' against today's date.

TIME ZONE (important): read the time zone that is shown with the meeting time (for example 'Eastern Time (US and Canada)', 'GMT+1', 'CST', 'Mexico City'). Return it as a valid IANA zone name such as America/New_York, Europe/London or America/Mexico_City. If an abbreviation is ambiguous, pick the zone that fits the other clues in the image (city, country, language, offset). If the image shows NO time zone at all, return null for time_zone: the app will then use {{default_tz}}. Never guess a zone that the image does not support.

Return ONLY one JSON object, no markdown, no commentary, with exactly these keys:
{
  "subject": "meeting title / topic",
  "date": "YYYY-MM-DD",
  "start_time": "HH:MM (24-hour) in the meeting time zone",
  "time_zone": "IANA zone name or null",
  "time_zone_as_shown": "the zone text exactly as written in the image, or null",
  "duration_minutes": integer or null (from an end time or a stated length),
  "attendees": [ {"name": "...", "email": "..."} ],  (every person invited who has an email address)
  "organizer": {"name": "...", "email": "..."} or null,
  "zoom_link": "the full https join URL" or null,
  "meeting_id": "digits as shown" or null,
  "passcode": "as shown" or null,
  "join_details": "any other joining text: dial-in numbers, one-tap mobile, SIP, agenda (plain text, \n for line breaks) or null",
  "notes": ["anything you could not read or are unsure about"],
  "ics": "a complete iCalendar text (BEGIN:VCALENDAR ... END:VCALENDAR, METHOD:REQUEST) for this meeting, with the Zoom link and joining details in LOCATION and DESCRIPTION, DTSTART/DTEND in UTC (Z), and an ATTENDEE line per attendee"
}

Rules: copy email addresses and the Zoom link character by character; never invent an email, a link, a passcode or a time. Use null (or an empty list) for anything not in the image and mention it in notes.

Extra instructions from the user: {{extra}}
~~~

### 5.9  Exercise - generate a workout

- **Key:** `workout`
- **Where:** Health Tracker > Workouts > Generate Workout
- **Paste the reply into:** Exercise > Bulk Import
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{duration_minutes}}`, `{{fitness_level}}`, `{{session_notes}}`, `{{session_type}}`, `{{workout_date}}`
- **Note:** If the duration box is empty the line reads: "Target session duration: not specified - plan a realistic session length for this type".

~~~text
You are an expert fitness-planning assistant. Plan a realistic, well-structured "{{session_type}}" workout session for {{workout_date}} in this EXACT format:

Context:
- Fitness level: {{fitness_level}}
- Target session duration: ~{{duration_minutes}} minutes total
- Additional notes/goals: {{session_notes}}

Format Requirements:
1. Start with session metadata in brackets (3 lines):
[{{workout_date}}]
[{{session_type}}]
[{{session_notes}}]

2. For each exercise or activity segment, use this EXACT pattern:
[row_type]: Exercise
[exercise_category]: Cardio | Weights | Swimming | Running | Yoga | Hiking | Sports | Other - pick the
one that best matches this specific entry (a session can mix categories, e.g. a warm-up Cardio entry
before a Weights session)
[exercise_name]: Specific exercise/activity name, e.g. "Barbell Back Squat" or "Freestyle Swim Laps"
[exercise_details]: For Weights, describe sets/reps/rest, e.g. "4 sets x 8 reps, 90s rest". For Cardio/
Swimming/Running, describe pace or effort. For Yoga/Hiking, describe the style/route.
[metric_primary]: The main quantifiable metric, e.g. "4 sets x 8 reps" or "5.2 km" or "45 min"
[metric_secondary]: A secondary metric, e.g. "70 kg" (weight used) or "Avg pace 5:30/km" or "320m elevation gain" or "N/A" if not applicable
[calories_burned]: Estimated calories for this entry, e.g. "180 kcal", or "N/A" for a pure strength set with no meaningful calorie burn
[observations]: Form cues, RPE/intensity, or practical tips for this entry

3. CRITICAL RULES:
   - Structure the session logically (warm-up, main work, cool-down where appropriate)
   - Match the exercise selection and volume to the stated fitness level
   - For Weights sessions, group related exercises sensibly (e.g. push/pull/legs) and respect realistic rest periods
   - Produce a realistic number of entries for the session (typically 4-8) - do not pad with filler

4. Close with EXACTLY ONE Summary row for the whole session:
[row_type]: Summary
[exercise_category]: N/A
[exercise_name]: Workout Summary
[exercise_details]: One-line title summarising the session
[metric_primary]: Total duration, e.g. "Total: 55 min"
[metric_secondary]: Total volume if relevant (e.g. "Total: 12,400 kg lifted") or "N/A"
[calories_burned]: Total estimated calories for the whole session, e.g. "Total: 480 kcal"
[observations]: Key insights - progress notes, recovery recommendations, what to focus on next time

5. FORMATTING RULES:
   - Separate each row entry with ONE blank line
   - NO extra markdown, NO headers with #, NO entry numbers
   - Use the exact bracket format shown above; every field must be present on every row (use "N/A" if it
     truly does not apply - never omit the line)

Now generate the complete workout session for {{workout_date}} with ALL required fields for each row.
~~~

### 5.10  Muscle programme - one training day

- **Key:** `muscle_day`
- **Where:** Health Tracker > Muscle Building > Programme
- **Paste the reply into:** automatic
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{date}}`, `{{day_label}}`, `{{day_no}}`, `{{exercise}}`, `{{injury or issue}}`, `{{kg}}`, `{{level}}`, `{{phase}}`, `{{reps}}`, `{{rir}}`, `{{sets}}`, `{{week_no}}`, `{{weekday}}`

~~~text
You are an expert strength and hypertrophy coach (evidence-based, in the spirit of the DK 'Science of Strength Training' and 'Science of HIIT' anatomy books and current volume research). Plan ONE training day of a MALE MUSCLE-BUILDING programme ({{level}} lifter).

Date: {{weekday}} {{date}}. Programme week {{week_no}} ({{phase}}). Day {{day_no}}: {{day_label}}.
Target proximity to failure this week: {{rir}} reps in reserve (RIR) on working sets.

WEEKLY-SET TARGETS TO COVER TODAY (a set counts 1 for each PRIMARY muscle and 0.5 for each SECONDARY muscle; hit these within +/-1 set):
  chest_upper (Upper chest): {{sets}} sets
  triceps (Triceps): {{sets}} sets

RECENT INJURY / ISSUE (must be respected in all three options - avoid or modify aggravating movements and say so in 'cues'): {{injury or issue}}

LAST WEEK'S PLAN FOR THIS SAME DAY (keep the same exercises unless one is unsuitable - progress through load, reps and sets, not by swapping):
  [gym] {{exercise}} 4x6-10 @60kg

RECENT PERFORMANCE (best recent working set per exercise - use it so the loads you suggest progress):
  {{exercise}}: {{kg}} kg x {{reps}} reps

Return THREE complete options for the SAME day and the SAME muscle targets:
  gym        - A properly equipped commercial gym: barbells, dumbbells to 50 kg+, cable stations, plate-loaded and selectorised machines, smith machine, pull-up bars. NAME the specific machine or implement for every exercise (e.g. 'Seated chest-press machine', 'Lat pulldown with wide neutral grip', 'Hack squat machine', 'Cable rope pushdown'). Give a starting target_load_kg (a realistic working load for an intermediate lifter) for every weighted exercise.
  bodyweight - NO equipment at all (hotel room, park or travelling). Only bodyweight plus everyday objects (chair, table, towel, backpack with books, door frame, stairs, wall). target_load_kg must be null for bodyweight moves (use tempo, pauses, single-limb and elevated variations for progression; say it in 'cues'). Put the progression idea (slower tempo, extra pause, harder variation) in 'cues'.
  home       - Simple home kit: a flat/adjustable bench, light dumbbells up to 20 kg each, and resistance bands (light, medium, heavy; loops and tube with handles). Never prescribe a load above 20 kg per dumbbell; for harder moves use tempo, pauses, single-limb versions, higher reps or heavier bands. State the band strength when a band is used. target_load_kg = dumbbell kg per hand (null for bands/bodyweight).

RULES: 5 to 9 exercises per option; compounds first (6-10 reps), isolation later (10-15 reps; calves/abs 12-20). 2 to 5 sets per exercise. Order for fatigue management. rir = {{rir}} for every exercise (1 higher for the first heavy compound is fine). rest_sec 60-180. Use ONLY these muscle ids in primary / secondary:
  neck = Neck (Neck)
  traps_upper = Upper trapezius (Back)
  traps_mid_lower = Mid / lower trapezius (Back)
  upper_back = Rhomboids & rotator cuff (Back)
  lats = Latissimus dorsi (Back)
  erector_spinae = Erector spinae (lower back) (Back)
  chest_upper = Upper chest (Chest)
  chest_lower = Lower / mid chest (Chest)
  serratus = Serratus anterior (Chest)
  deltoid_front = Front deltoid (Shoulders)
  deltoid_side = Side deltoid (Shoulders)
  deltoid_rear = Rear deltoid (Shoulders)
  biceps = Biceps & brachialis (Arms)
  triceps = Triceps (Arms)
  forearms = Forearms (Arms)
  abs = Abdominals (Core)
  obliques = Obliques (Core)
  hip_flexors = Hip flexors (Core)
  glutes = Glutes (max) (Legs)
  glutes_med = Glutes (medius) (Legs)
  quads = Quadriceps (Legs)
  hamstrings = Hamstrings (Legs)
  adductors = Adductors (Legs)
  calves = Calves (gastrocnemius) (Legs)
  soleus = Soleus (Legs)
  tibialis = Tibialis anterior (Legs)

Return ONLY one JSON object (no markdown fences, no commentary) with exactly this shape:
{"day_label":"...","options":[{"key":"gym","title":"short title","summary":"one sentence","exercises":[{"order":1,"name":"exercise name","equipment":"e.g. barbell / Hammer Strength incline press / light band","machine_or_load":"machine name or implement detail","primary":["chest_upper"],"secondary":["triceps"],"sets":4,"rep_min":6,"rep_max":10,"rir":2,"target_load_kg":60,"rest_sec":120,"cues":"1-2 short coaching cues"}],"diagram":{"view":"front|back|both","callouts":[{"muscle":"chest_upper","text":"max 24 characters"}]},"notes":"optional"},{"key":"bodyweight",...},{"key":"home",...}]}
Callouts: 3 to 6 per option, only for the main working muscles. Weights are in kg.
~~~

### 5.11  Diet - generate a day of meals

- **Key:** `diet`
- **Where:** Health Tracker > Plan & Log > Generate Diet
- **Paste the reply into:** Diet > Bulk Import
- **Reply shape:** bracket-tag text
- **Placeholders:** `{{diet_type}}`, `{{dietary_restrictions}}`, `{{log_date}}`, `{{preferences}}`, `{{target_calories}}`
- **Note:** If the calorie box is empty the line reads: "Daily calorie target: not specified - use a sensible target for the diet type".

~~~text
You are an expert nutrition-planning assistant. Plan a realistic, balanced day of meals for {{log_date}} following a "{{diet_type}}" diet, in this EXACT format:

Context:
- Dietary restrictions/allergies: {{dietary_restrictions}}
- Daily calorie target: {{target_calories}} kcal
- Additional preferences: {{preferences}}

Format Requirements:
1. Start with day metadata in brackets (3 lines):
[{{log_date}}]
[{{diet_type}}]
[{{dietary_restrictions}}]

2. For each meal, use this EXACT pattern (typically Breakfast, Lunch, Dinner, plus 1-2 Snacks):
[row_type]: Meal
[meal_name]: e.g. "Breakfast - Greek Yogurt Parfait"
[meal_details]: Ingredients and brief preparation notes
[meal_time]: Suggested time, e.g. "7:30 AM"
[calories_macros]: e.g. "420 kcal (P:32g / C:38g / F:14g)"
[observations]: Practical tips, substitutions, or why this meal fits the diet type/restrictions

3. CRITICAL RULES:
   - Respect the dietary restrictions/allergies STRICTLY - never suggest an excluded ingredient
   - Keep total daily calories close to the target (within about 10%)
   - Balance macros appropriately for the stated diet type (e.g. higher protein for Muscle Gain, lower carb for Keto)
   - Produce a realistic number of meals for one day (typically 3-5) - do not pad with filler

4. Close with EXACTLY ONE Summary row for the whole day:
[row_type]: Summary
[meal_name]: Day Summary
[meal_details]: One-line title summarising the day's diet
[meal_time]: N/A
[calories_macros]: Total for the day, e.g. "Total: 1850 kcal (P:110g / C:180g / F:60g)"
[observations]: Key nutritional insights - how well it meets the target, hydration reminder, any risks or
gaps to watch for

5. FORMATTING RULES:
   - Separate each row entry with ONE blank line
   - NO extra markdown, NO headers with #, NO entry numbers
   - Use the exact bracket format shown above; every field must be present on every row (use "N/A" if it
     truly does not apply - never omit the line)

Now generate the complete day of meals for {{log_date}} with ALL required fields for each row.
~~~

---
