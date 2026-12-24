# =============================================================================
# Cambridge MBA 2024/2025 Dashboard
# Single-file R Shiny application (app.R)
# Source: Cambridge Judge Business School MBA Programme Handbook 2024/2025
#
# Required packages:
# install.packages(c("shiny", "shinydashboard", "DT", "plotly", "dplyr", "lubridate", "htmltools"))
# Run with: shiny::runApp("app.R")  or open in RStudio and click "Run App"
# =============================================================================

library(shiny)
library(shinydashboard)
library(DT)
library(plotly)
library(dplyr)
library(lubridate)
library(htmltools)

# -----------------------------------------------------------------------------
# Helper: standard styled box
# -----------------------------------------------------------------------------
info_box <- function(title, content, width = 12) {
  box(title = title, status = "primary", solidHeader = TRUE, width = width, HTML(content))
}

# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

# Full course list (Handbook section 1.2)
course_data <- data.frame(
  Term = c(rep("Michaelmas", 9), rep("Lent", 9), rep("Easter", 7), "Summer"),
  Code = c("MBA1", "MBA2", "MBA4", "MBA5", "MBA7", "MBA8", "MBA108", "MBA117", "MBA9",
           "MBA10", "MBA11", "MBA12", "MBA33", "MBA116", "MBA34", "Various", "Various", "Various",
           "MBA15", "MBA54", "MBA98", "Various", "Various", "Various", "MBA35",
           "MBA36"),
  Course = c("Microeconomics", "Management Science", "Corporate Finance",
             "Financial Reporting and Analysis", "Organisational Behaviour & Leadership",
             "Management Praxis", "Business and Sustainable Development",
             "Organisations vs Markets: Designs and Incentives", "Cambridge Venture Project",
             "Strategy", "Marketing", "Corporate Governance & Ethics", "The Negotiations Lab",
             "Digital Business", "Global Consulting Project",
             "Lent Elective 1", "Lent Elective 2", "Lent Elective 3",
             "Operations Management", "Macroeconomics", "Advanced Strategy",
             "Easter Elective 1", "Easter Elective 2", "Easter Elective 3",
             "Concentration Project",
             "Summer Term Activity"),
  Type = c(rep("Core", 8), "Project",
           rep("Core", 5), "Project", rep("Elective", 3),
           rep("Core", 3), rep("Elective", 3), "Concentration",
           "Summer"),
  Credits = c(3, 6, 6, 6, 6, 6, 3, 3, 6,
              6, 6, 3, 6, 3, 12, 3, 3, 3,
              6, 3, 3, 3, 3, 3, 6,
              6),
  stringsAsFactors = FALSE
)

# Calendar events (Handbook sections 1.1, 1.4, 1.5, 1.7)
calendar_events <- data.frame(
  Date = as.Date(c(
    "2024-09-16", "2024-11-04", "2024-11-13", "2024-11-19", "2024-12-02",
    "2024-12-09", "2024-12-13", "2025-01-13", "2025-02-18", "2025-02-24",
    "2025-03-10", "2025-03-14", "2025-03-17", "2025-04-18", "2025-04-22",
    "2025-05-02", "2025-05-30", "2025-06-09", "2025-06-16", "2025-06-17",
    "2025-06-19", "2025-06-20", "2025-06-30", "2025-07-11", "2025-09-12")),
  Event = c(
    "Michaelmas Term starts", "Professional Development: Project & Careers Week (4-8 Nov)",
    "Lent Elective Selection opens", "Lent Elective Selection closes",
    "CVP Presentations (w/c 2 Dec)", "Michaelmas Examinations (w/c 9 Dec)",
    "Michaelmas Term ends", "Lent Term starts",
    "Easter Elective & Concentration Selection opens",
    "Easter Elective & Concentration Selection closes",
    "Lent Examinations (w/c 10 Mar)", "Lent Term ends",
    "Global Consulting Project starts", "Global Consulting Project ends",
    "Easter Term starts", "Summer Activity Selection opens",
    "Summer Activity Selection closes", "Easter Examinations (w/c 9 Jun)",
    "Capstone Week starts / Board Impact", "Concentration Presentations (17-18 Jun)",
    "Future Forum (19-20 Jun)", "Easter Term ends", "Summer Term starts",
    "Last date for Summer Activity changes", "Summer reports due (14:00 UK)"),
  Type = c(
    "Term", "Special", "Selection", "Selection", "Project",
    "Exam", "Term", "Term", "Selection", "Selection",
    "Exam", "Term", "Project", "Project", "Term",
    "Selection", "Selection", "Exam", "Special", "Project",
    "Special", "Term", "Term", "Deadline", "Deadline"),
  stringsAsFactors = FALSE
)

event_colors <- c(Term = "#FF8C00", Exam = "#DC143C", Project = "#228B22",
                  Selection = "#1E90FF", Special = "#B8860B", Deadline = "#8B008B")

# -----------------------------------------------------------------------------
# CSS
# -----------------------------------------------------------------------------
app_css <- "
  .skin-blue .main-header .navbar { background-color: #FF8C00 !important; }
  .skin-blue .main-header .logo { background-color: #FF8C00 !important; color: #000 !important; font-weight: bold; }
  .skin-blue .main-header .logo:hover { background-color: #FF7F00 !important; }
  .skin-blue .main-sidebar { background-color: #B8860B !important; }
  .skin-blue .main-sidebar .sidebar .sidebar-menu .active a { background-color: #FFD700 !important; color: #000 !important; font-weight: bold; }
  .skin-blue .main-sidebar .sidebar .sidebar-menu a { color: #000 !important; }
  .skin-blue .main-sidebar .sidebar .sidebar-menu a:hover { background-color: #DAA520 !important; color: #000 !important; }
  .content-wrapper { background-color: #FFF8DC !important; }
  .box { background-color: #FFFFE0 !important; border: 2px solid #DAA520 !important; border-radius: 8px !important;
         box-shadow: 0 4px 8px rgba(218,165,32,0.3) !important; }
  .box.box-primary { border-top-color: #FF8C00 !important; border-top-width: 4px !important; }
  .box.box-primary .box-header { color: #000 !important; background: linear-gradient(135deg, #FF8C00, #FFD700) !important;
         border-radius: 6px 6px 0 0 !important; border-bottom: 2px solid #DAA520 !important; }
  .box.box-primary .box-header .box-title { font-size: 18px !important; font-weight: bold !important; }
  .box-body { background-color: #FFFACD !important; color: #333 !important; padding: 20px !important; }
  p { color: #2F4F4F !important; line-height: 1.6 !important; }
  strong { color: #B8860B !important; }
  li { color: #2F4F4F !important; margin-bottom: 5px !important; }
  .example-box { background-color: #F0E68C; border: 1px solid #DAA520; border-radius: 5px; padding: 10px; margin: 10px 0; }
  .benefits { background-color: #E6FFE6; border-left: 4px solid #228B22; padding: 10px; margin: 10px 0; }
  .disadvantages { background-color: #FFE6E6; border-left: 4px solid #DC143C; padding: 10px; margin: 10px 0; }
  .alert-box { background-color: #FFF0F0; border: 2px dashed #DC143C; border-radius: 5px; padding: 10px; margin: 10px 0; }
  a { color: #FF8C00 !important; text-decoration: none !important; }
  a:hover { color: #FF7F00 !important; text-decoration: underline !important; }
  .small-box { border-radius: 8px !important; }
  ::-webkit-scrollbar { width: 12px; }
  ::-webkit-scrollbar-track { background: #FFF8DC; }
  ::-webkit-scrollbar-thumb { background: #DAA520; border-radius: 6px; }
"

# -----------------------------------------------------------------------------
# UI
# -----------------------------------------------------------------------------
ui <- dashboardPage(
  dashboardHeader(title = "Cambridge MBA 2024/25", titleWidth = 260),

  dashboardSidebar(
    width = 260,
    sidebarMenu(
      menuItem("Course Structure", tabName = "structure", icon = icon("graduation-cap")),
      menuItem("Academic Calendar", tabName = "calendar", icon = icon("calendar")),
      menuItem("Term Dates & Key Events", tabName = "term_dates", icon = icon("clock")),
      menuItem("Grades & Assessment", tabName = "grades", icon = icon("chart-line")),
      menuItem("Experiential Learning", tabName = "projects", icon = icon("project-diagram")),
      menuItem("Electives & Concentrations", tabName = "electives", icon = icon("bookmark")),
      menuItem("Summer Term Options", tabName = "summer", icon = icon("sun")),
      menuItem("Attendance & Conduct", tabName = "conduct", icon = icon("user-check")),
      menuItem("Academic Integrity", tabName = "integrity", icon = icon("shield-alt")),
      menuItem("Visas, NDA & Funding", tabName = "visas", icon = icon("passport")),
      menuItem("Student Support", tabName = "support", icon = icon("hands-helping")),
      menuItem("Policies & Procedures", tabName = "policies", icon = icon("file-alt")),
      menuItem("Study Groups & Streams", tabName = "groups", icon = icon("users")),
      menuItem("Feedback & Representation", tabName = "feedback", icon = icon("comments")),
      menuItem("Contact Information", tabName = "contact", icon = icon("phone"))
    )
  ),

  dashboardBody(
    tags$head(tags$style(HTML(app_css))),

    tabItems(

      # ---------------------------------------------------------------- Tab 1
      tabItem(tabName = "structure",
        fluidRow(
          valueBox(123, "Total Assessed Credits", icon = icon("star"), color = "orange", width = 3),
          valueBox("50%", "Overall Pass Mark", icon = icon("check"), color = "yellow", width = 3),
          valueBox(6, "Electives Required", icon = icon("bookmark"), color = "orange", width = 3),
          valueBox("75%", "Minimum Attendance per Course", icon = icon("user-check"), color = "yellow", width = 3)
        ),
        fluidRow(
          info_box("Cambridge MBA Course Overview", "
            <p>The Cambridge MBA is a <strong>one-year (12-month), full-time programme</strong> with
            <strong>123 assessed credits</strong> across four terms: Michaelmas, Lent, Easter and Summer.</p>
            <p><strong>To pass the MBA you must:</strong></p>
            <ol>
              <li>Achieve <strong>50% overall</strong> across your 123 assessed credits</li>
              <li>Have <strong>diligently attended</strong> all courses for credit</li>
            </ol>
            <p>Each module is weighted by its credits in the overall grade. You must submit all coursework
            (even if late) to fulfil the credit requirement. All marks are provisional until confirmed at the final Exam Board.</p>
            <p>Learn more: <a href='https://www.jbs.cam.ac.uk/programmes/mba/' target='_blank'>Cambridge Judge Business School MBA</a></p>")
        ),
        fluidRow(
          box(title = "Credits by Component", status = "primary", solidHeader = TRUE, width = 6,
              plotlyOutput("credits_chart")),
          box(title = "Credits by Term", status = "primary", solidHeader = TRUE, width = 6,
              plotlyOutput("term_credits_chart"))
        ),
        fluidRow(
          box(title = "Credit Summary", status = "primary", solidHeader = TRUE, width = 5,
              DT::dataTableOutput("credits_table")),
          box(title = "Complete Course List (Handbook 1.2)", status = "primary", solidHeader = TRUE, width = 7,
              selectInput("term_filter", "Filter by term:",
                          choices = c("All", "Michaelmas", "Lent", "Easter", "Summer")),
              DT::dataTableOutput("full_course_structure"))
        ),
        fluidRow(
          info_box("Teaching Approach", "
            <div class='example-box'>
            <ul>
              <li><strong>Blended learning:</strong> face-to-face interactive teaching plus structured online activities (video, readings, small-group work)</li>
              <li><strong>Peer learning:</strong> central to the programme through study groups of 6-7 students</li>
              <li><strong>Preparation:</strong> a minimum of <strong>two hours</strong> outside class to prepare for every class and timetabled session</li>
              <li><strong>Participation:</strong> you may be called on to speak or present in class</li>
              <li><strong>Materials:</strong> course outlines, readings and assessment details are on <strong>learn.jbs</strong> at the start of each term</li>
              <li><strong>Faculty assume</strong> you have read and reviewed all required material before every session</li>
            </ul></div>", width = 6),
          info_box("University Regulations & Faith Holidays", "
            <div class='example-box'>
            <ul>
              <li>All Cambridge degrees, including the MBA, are bound by <strong>University regulations</strong> (academic, operational, health & safety)</li>
              <li>See Degree Regulations, Postgraduate Student Information and the University Reporter for course updates</li>
              <li>The timetable cannot avoid all clashes with faith dates; contact the MBA Programme Team with concerns</li>
              <li>See the University's <em>Faith Provision in University Exams</em> policy</li>
            </ul></div>", width = 6)
        )
      ),

      # ---------------------------------------------------------------- Tab 2
      tabItem(tabName = "calendar",
        fluidRow(
          info_box("Academic Year Calendar", "
            <p>The academic year runs from <strong>16 September 2024 to 12 September 2025</strong>.
            Check your timetable regularly for changes; download instructions are on SharePoint.</p>")
        ),
        fluidRow(
          box(title = "Full-Year Timeline", status = "primary", solidHeader = TRUE, width = 12,
              plotlyOutput("year_timeline", height = "420px"))
        ),
        fluidRow(
          box(title = "Monthly View", status = "primary", solidHeader = TRUE, width = 7,
              selectInput("month_select", "Select month:",
                          choices = c("September 2024" = "2024-09", "October 2024" = "2024-10",
                                      "November 2024" = "2024-11", "December 2024" = "2024-12",
                                      "January 2025" = "2025-01", "February 2025" = "2025-02",
                                      "March 2025" = "2025-03", "April 2025" = "2025-04",
                                      "May 2025" = "2025-05", "June 2025" = "2025-06",
                                      "July 2025" = "2025-07", "August 2025" = "2025-08",
                                      "September 2025" = "2025-09"),
                          selected = "2024-09"),
              plotlyOutput("calendar_plot")),
          box(title = "Events This Month", status = "primary", solidHeader = TRUE, width = 5,
              DT::dataTableOutput("month_events_table"))
        ),
        fluidRow(
          box(title = "All Key Dates", status = "primary", solidHeader = TRUE, width = 12,
              DT::dataTableOutput("key_dates"))
        )
      ),

      # ---------------------------------------------------------------- Tab 3
      tabItem(tabName = "term_dates",
        fluidRow(
          info_box("Term Dates 2024/2025", "
            <div class='alert-box'><p><strong>Important:</strong> MBA term dates may differ from University of
            Cambridge or College publications. You must be available for classes and group work during term time
            <strong>and the GCP project period</strong>.</p></div>")
        ),
        fluidRow(
          info_box("Michaelmas Term", "
            <div class='example-box'><h4>16 September - 13 December 2024</h4><ul>
            <li><strong>Professional Development (Project & Careers Week):</strong> 4-8 November</li>
            <li><strong>Lent elective selection:</strong> 13-19 November</li>
            <li><strong>CVP Presentations:</strong> week commencing 2 December</li>
            <li><strong>Examinations:</strong> week commencing 9 December</li>
            </ul></div>", width = 6),
          info_box("Lent Term", "
            <div class='example-box'><h4>13 January - 14 March 2025</h4><ul>
            <li><strong>Easter elective & concentration selection:</strong> 18-24 February</li>
            <li><strong>Examinations:</strong> week commencing 10 March</li>
            <li><strong>Global Consulting Project:</strong> 17 March - 18 April (Easter vacation)</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          info_box("Easter Term", "
            <div class='example-box'><h4>22 April - 20 June 2025</h4><ul>
            <li><strong>Summer activity selection:</strong> 2-30 May</li>
            <li><strong>Examinations:</strong> week commencing 9 June</li>
            <li><strong>Capstone Week:</strong> 16-20 June (mandatory)</li>
            <li>Board Impact 16 June; Concentration presentations 17-18 June; Future Forum 19-20 June</li>
            </ul></div>", width = 6),
          info_box("Summer Term", "
            <div class='example-box'><h4>30 June - 12 September 2025</h4><ul>
            <li><strong>No changes to Summer Activity choices after:</strong> 11 July 2025</li>
            <li><strong>Placements:</strong> minimum 6 weeks, starting at least 6 weeks before the deadline</li>
            <li><strong>All summer reports due:</strong> Friday 12 September 2025, 14:00 UK time</li>
            <li><strong>No extensions</strong> to the summer deadline</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          box(title = "Selection Windows", status = "primary", solidHeader = TRUE, width = 12,
              DT::dataTableOutput("selection_windows"))
        ),
        fluidRow(
          info_box("Capstone Week (16-20 June 2025)", "
            <div class='benefits'><p>The final week of Easter Term: complete concentration projects, explore boardroom
            protocol, and engage with business and leadership topics from industry experts, researchers and practitioners.</p></div>
            <div class='disadvantages'><p><strong>Attendance is mandatory.</strong> Non-attendance may result in a
            negative MBA Commitment rating.</p></div>")
        )
      ),

      # ---------------------------------------------------------------- Tab 4
      tabItem(tabName = "grades",
        fluidRow(
          info_box("Assessment System", "
            <p>The pass mark is <strong>50% overall</strong> across 123 credits, consistent with leading UK business schools,
            with <strong>relatively few marks above 70%</strong>. The average mark for any course normally falls in the
            <strong>60-70% range</strong>; marks may be scaled to keep them in this range.</p>
            <ul>
              <li>The MBA is <strong>not a classed degree</strong>; a <strong>distinction</strong> is awarded for work of special merit</li>
              <li>Overall student ranking and the final degree mark are <strong>not released</strong></li>
              <li>Your final mark is the credit-weighted average of raw marks approved at the final Exam Board</li>
            </ul>")
        ),
        fluidRow(
          box(title = "Cambridge Marking Standards (Handbook 3.1)", status = "primary", solidHeader = TRUE, width = 8,
              DT::dataTableOutput("marking_standards")),
          box(title = "GPA Conversion (Fulbright Commission)", status = "primary", solidHeader = TRUE, width = 4,
              DT::dataTableOutput("gpa_conversion"))
        ),
        fluidRow(
          box(title = "Mark Bands", status = "primary", solidHeader = TRUE, width = 6,
              plotlyOutput("grading_scale")),
          info_box("Types of Assessment", "
            <div class='example-box'>
            <h4>Coursework</h4><ul>
              <li>Group presentation / Group assignment</li>
              <li>Individual presentation</li>
              <li>Individual assignment (essay, report, case writing, business plan, executive summary, letter, reflective piece, take-home test)</li>
              <li>Class participation (non-standard at Cambridge; see course descriptions)</li>
              <li>Project work</li></ul>
            <h4>Tests & Examinations</h4><ul>
              <li>Formal University Examination (seated, in person)</li>
              <li>Formal University Examination (online, take home)</li>
              <li>Class tests (online / seated in person) and quizzes</li></ul>
            <p>Formal confirmation of assessment type per module is published termly in the <strong>Reporter</strong>.</p>
            </div>", width = 6)
        ),
        fluidRow(
          info_box("Formal Examinations & Vivas", "
            <div class='disadvantages'><ul>
              <li>Below <strong>40%</strong> in an exam that forms the <strong>full</strong> assessment: you will be asked to attend an <strong>oral examination (viva)</strong></li>
              <li>If the viva is not passed, the case goes to the <strong>Chair of Examiners</strong></li>
              <li>Below 40% in an exam forming <strong>part</strong> of the assessment: the aggregate mark is used; action only if that is below 40%</li>
              <li>No more than <strong>one viva</strong> can take place when a student has not reached 40%</li>
              <li>The original mark stays unchanged on your transcript</li>
              <li>If you fail the degree on exam-assessed modules, Examiners may offer a viva before or on the day of the Examiners' meeting</li>
            </ul></div>", width = 6),
          info_box("Key Assessment Rules", "
            <div class='example-box'><ul>
              <li><strong>No re-grading</strong> of formal examinations</li>
              <li><strong>No resits or resubmission</strong> of coursework without specific permission</li>
              <li><strong>No dispensation</strong> for non-attendance or late online exams without evidence of mitigating circumstances</li>
              <li><strong>Missed assessments:</strong> no retake without University permission (Allowances process)</li>
              <li><strong>Missed in-class test</strong> without exceptional circumstances: mark of <strong>0%</strong></li>
              <li><strong>Submit all coursework</strong>, even if late, to fulfil credit requirements</li>
              <li><strong>Assessment queries:</strong> mba-assessment@jbs.cam.ac.uk</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          info_box("Assessment Policies (see Handbook sections 3.2-3.12)", "
            <div class='example-box'><ul>
              <li><strong>Late Submission:</strong> lateness penalties apply (see section 3.4, which also covers MFin courses)</li>
              <li><strong>Extensions:</strong> formal process for mitigating circumstances (section 3.5)</li>
              <li><strong>Word Count:</strong> penalties apply for exceeding limits (section 3.6)</li>
              <li><strong>Re-marking:</strong> formal request process (section 3.10)</li>
              <li><strong>Plagiarism & Collusion:</strong> all submissions checked (section 3.11)</li>
              <li><strong>Transcripts:</strong> see section 3.12</li>
            </ul></div>")
        )
      ),

      # ---------------------------------------------------------------- Tab 5
      tabItem(tabName = "projects",
        fluidRow(
          info_box("Experiential Learning Projects", "
            <p>Three projects: two team-based (CVP and GCP) and one Summer Term option. Key dates, briefing notes,
            templates and marking guidelines are on the MBA Programme site and learn.jbs.</p>
            <p>Projects must comply with University <strong>Research Ethics</strong>, <strong>GDPR</strong> and required <strong>risk assessments</strong>.</p>")
        ),
        fluidRow(
          box(title = "Project Timeline", status = "primary", solidHeader = TRUE, width = 8,
              plotlyOutput("projects_timeline")),
          box(title = "Project Credits", status = "primary", solidHeader = TRUE, width = 4,
              plotlyOutput("project_credits"))
        ),
        fluidRow(
          info_box("Cambridge Venture Project (CVP)", "
            <div class='benefits'><strong>6 credits | Michaelmas Term</strong><ul>
            <li>Work with your <strong>study group</strong> as a team</li>
            <li>Market research project for an organisation from the Cambridge/London area</li>
            <li>Runs alongside core teaching; linked to <strong>Management Praxis</strong> and the CVP Research Methods course</li>
            <li><strong>Deliverables:</strong> Project Initiation Document (PID) + final presentation in December</li>
            <li>Graded by CJBS faculty; client and mentor attend but <strong>do not affect your grade</strong></li>
            </ul></div>", width = 4),
          info_box("Global Consulting Project (GCP)", "
            <div class='benefits'><strong>12 credits | Lent Term (17 Mar - 18 Apr)</strong><ul>
            <li>Consulting team for a commercial, public sector or not-for-profit client, UK or abroad</li>
            <li><strong>Four weeks full-time</strong> over the Easter vacation</li>
            <li>Apply for a Projects Team project or initiate your own via your contacts</li>
            <li><strong>Deliverables:</strong> PID (per group), risk assessment (per student), final report (per group)</li>
            <li>Client may pay expenses (confirmed during sourcing)</li>
            <li>No team changes after allocation; no involvement in other projects</li>
            </ul></div>", width = 4),
          info_box("Summer Individual Project / Work Placement", "
            <div class='benefits'><strong>6 credits | Summer Term</strong><ul>
            <li><strong>IP:</strong> bespoke study for a client; <strong>WP:</strong> internship with a client firm</li>
            <li>One client, full-time, <strong>minimum six weeks</strong></li>
            <li>Self-sourced; client generally pays out-of-pocket expenses</li>
            <li>Assessed by a <strong>reflective report</strong> in early September</li>
            <li><strong>No formal funding</strong> from CJBS</li>
            </ul></div>", width = 4)
        ),
        fluidRow(
          info_box("Project Initiation Document (PID)", "
            <div class='example-box'><ul>
            <li>Completed for every project with input from client and supervisor/mentor</li>
            <li>CVP and GCP teams are <strong>marked against the PID</strong>, so it must accurately reflect what you agreed</li>
            <li>Summer PID must state scope, extra deliverables, expenses, timelines and whether paid or unpaid; it is shared with the marker</li>
            <li>Fundamentals should not change once signed off; contact <strong>mbaprojects@jbs.cam.ac.uk</strong> early if scope must change</li>
            <li><strong>Failure to submit a complete Summer PID by the deadline means automatic reallocation to the Research Paper option</strong></li>
            </ul></div>", width = 6),
          info_box("Risk Assessment & Travel", "
            <div class='example-box'><ul>
            <li>A <strong>legal requirement</strong> for all work outside the University, including trips to London, remote and overseas projects</li>
            <li>Individual and student-specific; every student completes their own on learn.jbs</li>
            <li>Purpose: identify hazards, assess risks, plan minimisation/avoidance</li>
            <li><strong>University travel insurance</strong> available at no extra cost for overseas project travel (may require proof of risk assessment)</li>
            <li><strong>Visa letters:</strong> email mbahelpdesk with full name, passport number, nationality, travel dates, country, purpose and client; allow <strong>two working days</strong></li>
            <li>No visa letters for recreational or non-course activities</li>
            </ul></div>", width = 6)
        )
      ),

      # ---------------------------------------------------------------- Tab 6
      tabItem(tabName = "electives",
        fluidRow(
          info_box("Electives & Concentrations Overview", "
            <p>Complete <strong>six electives for credit</strong>: <strong>three in Lent</strong> and <strong>three in Easter</strong>.
            Subject choices vary year to year. You cannot take more than six electives for credit or take electives that clash on the timetable.</p>
            <p>Browse courses: <a href='https://www.jbs.cam.ac.uk/programmes/mba/curriculum/electives/' target='_blank'>MBA Electives</a></p>")
        ),
        fluidRow(
          box(title = "Electives by Term", status = "primary", solidHeader = TRUE, width = 6,
              plotlyOutput("electives_chart")),
          info_box("Elective Selection: Step by Step", "
            <div class='example-box'><ol>
              <li>Read the materials on the MBA Programme site</li>
              <li>Attend the <strong>mandatory</strong> elective information session in person</li>
              <li>Review the clash grid and subject information</li>
              <li>Note the capped classes you want</li>
              <li>Ask faculty subject questions; discuss with the Programme Team if needed</li>
              <li>Choose back-up choices</li>
              <li>Mark the window dates in your calendar (be ready at opening for capped classes)</li>
              <li>Make and confirm selections before the window closes</li>
            </ol>
            <p><strong>No changes after the window closes.</strong> Choices are confirmed <strong>two weeks</strong> after it closes.</p>
            </div>", width = 6)
        ),
        fluidRow(
          info_box("Selection Rules", "
            <div class='disadvantages'><ul>
              <li><strong>First come, first served</strong>; confirm early</li>
              <li>Popular classes may be capped during selection; you will be emailed if a class closes</li>
              <li>Timetables cannot be rescheduled for clashes, and non-attendance due to clashes is not allowed</li>
              <li><strong>Classes with fewer than ten students will be cancelled</strong>; alternatives will be discussed</li>
              <li>Some MFin-parented courses are open to MBAs in Lent/Easter; MFin rules and policies then apply</li>
            </ul></div>", width = 6),
          info_box("Auditing Policy", "
            <div class='example-box'><ul>
              <li>Possibly <strong>one audit class per term</strong>, registered during the selection window</li>
              <li>Auditors must take a full and active part and attend all sessions in full</li>
              <li>No assessment submitted; does <strong>not</strong> appear on transcript</li>
              <li>Cannot switch an audit class to credit</li>
              <li>Not all electives permit auditors; <strong>concentrations cannot be audited</strong></li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          box(title = "The Nine Concentrations", status = "primary", solidHeader = TRUE, width = 6,
              DT::dataTableOutput("concentrations_table")),
          info_box("Concentration Requirements (6 credits)", "
            <div class='benefits'><ol>
              <li>Choose an elective portfolio in Lent and Easter in line with prerequisites, with <strong>at least two of six electives</strong> in your concentration area</li>
              <li>Attend <strong>all four Coach Nights</strong> (Easter Term evenings) and any additional sessions, e.g. site visits</li>
              <li>Complete the <strong>Concentration Group Project</strong> (c. 40 hours per person) and present to a mock panel/board</li>
            </ol>
            <ul>
              <li>Only <strong>one</strong> concentration per student; chosen in the Easter selection window (18-24 Feb)</li>
              <li>Each is led by a Coach, an expert in the field</li>
              <li>Coach Nights run at the same time; you cannot attend sessions of other concentrations</li>
              <li>Concentrations with fewer than 10 students will be cancelled</li>
              <li>In-person attendance at presentations (17-18 June) is mandatory</li>
            </ul></div>", width = 6)
        )
      ),

      # ---------------------------------------------------------------- Tab 7
      tabItem(tabName = "summer",
        fluidRow(
          info_box("Summer Term Activity (MBA36, 6 credits)", "
            <p>Undertaken June-September, the Summer activity adds depth to the core curriculum and lets you explore career options,
            consolidate learning and create opportunities in target areas. Start thinking about it at the beginning of the course.</p>
            <ul>
              <li><strong>Selection window:</strong> 2-30 May 2025</li>
              <li><strong>No changes after:</strong> 11 July 2025</li>
              <li><strong>Deadline:</strong> Friday 12 September 2025, 14:00 UK time (no extensions)</li>
              <li>All deliverables are fine graded and marked in line with standard marking</li>
            </ul>")
        ),
        fluidRow(
          box(title = "Summer Options Compared", status = "primary", solidHeader = TRUE, width = 12,
              DT::dataTableOutput("summer_options"))
        ),
        fluidRow(
          info_box("Work Placement & Individual Project", "
            <div class='benefits'><ul>
              <li>Minimum <strong>6 weeks</strong> with one client; must start at least 6 weeks before the deadline</li>
              <li>Reflective report max <strong>4,000 words</strong>; mark based on PID and report</li>
              <li>Client deliverables likely in addition (confirm in advance)</li>
            </ul></div>", width = 4),
          info_box("Research Paper & Case Writing", "
            <div class='benefits'><ul>
              <li><strong>Research Paper</strong> (max 4,000 words): general management or a concentration area, written for a business audience (HBR / Sloan style), rooted in academic frameworks</li>
              <li><strong>Case Writing</strong> (max 4,000 words): investigate a real organisation's major challenge through interviews and desk research; written as a teaching case</li>
            </ul></div>", width = 4),
          info_box("Important Considerations", "
            <div class='disadvantages'><ul>
              <li>Graduate/Student visa holders on a WP or IP must do it as a <strong>credit-bearing</strong> option</li>
              <li><strong>Lean Six Sigma</strong> is the only summer option open to auditors</li>
              <li><strong>No CJBS funding</strong> for IPs/WPs</li>
              <li>Incomplete PID by deadline means reallocation to Research Paper</li>
              <li>Risk assessment mandatory</li>
            </ul></div>", width = 4)
        )
      ),

      # ---------------------------------------------------------------- Tab 8
      tabItem(tabName = "conduct",
        fluidRow(
          info_box("Diligent Attendance", "
            <p>To be awarded the MBA, <strong>'diligent attendance'</strong> is required: attend all compulsory credited classes,
            lectures, seminars and workshops, and contribute fully to all group work.</p>
            <div class='alert-box'><p><strong>Absence must not exceed 25% of any credit-bearing core, concentration, elective
            course or workshop.</strong> Otherwise a recommendation may be made <strong>not to award the MBA</strong>, regardless of your marks.</p></div>")
        ),
        fluidRow(
          box(title = "Absence Reasons: Accepted vs Not Accepted", status = "primary", solidHeader = TRUE, width = 6,
              DT::dataTableOutput("absence_table")),
          info_box("If You Cannot Attend", "
            <div class='example-box'><ul>
              <li>Submit the <strong>Absence Request Form</strong> on the MBA Programme site, usually at least <strong>24 hours in advance</strong></li>
              <li>A medical certificate, interview confirmation or other evidence is usually required</li>
              <li><strong>Submitting a request is not permission</strong></li>
              <li>Also contact the lecturer; failure to do so may reduce your marks</li>
              <li>No timetable allowance for different time zones</li>
              <li>Catch-up arrangements are at the Programme Office's discretion, often with your study group and College</li>
              <li>Missing an exam/assessed presentation goes through the formal <strong>Allowances</strong> process with your College</li>
              <li>Attendance is recorded automatically; set up the attendance software per the guide</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          info_box("The MBA Teamwork Promise", "
            <div class='benefits'><ul>
              <li>Participate actively in team decisions, showing leadership and team spirit</li>
              <li>Contribute equal to or more than teammates in time, intellectual effort and initiative</li>
              <li>Complete assigned tasks punctually and to a presentable standard</li>
              <li>Encourage others; give and invite constructive, timely feedback</li>
              <li>Attend all agreed team meetings on time (notify the team if ill or in an emergency)</li>
              <li>Keep up to date with classes, readings and pre-recorded lectures</li>
              <li>Ensure no contribution is plagiarised; share your sources</li>
              <li>Respect all MBA students and the CJBS community</li>
            </ul>
            <p>Unresolved complaints may go to the Programme Director or Chair of Examiners, who may impose penalties (e.g. mark reductions).
            <strong>Peer assessment</strong> on consulting projects may affect your grade.</p></div>", width = 6),
          info_box("Professional Conduct", "
            <div class='example-box'><ul>
              <li>Courtesy and respect for colleagues, faculty, staff and external visitors</li>
              <li><strong>Arrive on time</strong>: if late you may be asked to leave, and it is marked as non-attendance</li>
              <li>Mobile phones off before lectures, the Business Information Centre or Computer Lab</li>
              <li>No laptops/phones unless invited; lecturers may enforce a 'no laptop' rule</li>
              <li><strong>No filming</strong> of lectures or seminars</li>
              <li>Nameplate visible in person; camera on and proper name online, with a professional background</li>
              <li>Business attire for events, especially careers events (online too)</li>
              <li>No smoking in the building; alcohol only at official CJBS receptions</li>
              <li>Registered for an event and didn't attend? You may be charged its costs; repeated no-shows mean exclusion</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          info_box("Commitment Rating", "
            <div class='disadvantages'><p>Students who are consistently disengaged, repeatedly late with coursework, consistently absent,
            break the Code of Conduct or Teamwork Promise, or treat others disrespectfully are listed with a <strong>'poor commitment rating'</strong>.
            Project peer reviews are taken into account.</p><ul>
              <li>Reviewed termly in interviews with the Head of Programme and MBA Director</li>
              <li>Retained for future employer/institution recommendation requests</li>
              <li>Used to manage permission to attend School and Programme events</li>
              <li>Unlikely to receive recommendations or case competition funding</li>
              <li>Reported to the Chair of Examiners; unlikely to receive a <strong>distinction</strong> or <strong>Director's Award</strong></li>
            </ul></div>")
        )
      ),

      # ---------------------------------------------------------------- Tab 9
      tabItem(tabName = "integrity",
        fluidRow(
          info_box("Academic Integrity Standards", "
            <p>Cambridge maintains world-class standards for academic integrity. See Handbook section 3.11 (Plagiarism and Collusion) and the
            <a href='https://www.plagiarism.admin.cam.ac.uk/' target='_blank'>University plagiarism guidance</a>.</p>")
        ),
        fluidRow(
          info_box("Prohibited Practices", "
            <div class='disadvantages'><ul>
              <li>Using others' work without citation</li>
              <li>Recycling past work without disclosure</li>
              <li>Unauthorised collaboration (collusion)</li>
              <li>Using <strong>unfair means</strong> in any University exam, or possessing unauthorised materials</li>
              <li>Assisting another candidate to use unfair means</li>
            </ul></div>", width = 6),
          info_box("Generative AI", "
            <div class='disadvantages'><ul>
              <li>Follow the AI rules set for each assessment and the University's guidance</li>
              <li>Do not submit AI-generated content as your own work</li>
              <li>Disclose any AI assistance where required</li>
              <li>Undisclosed or prohibited AI use may be treated as academic misconduct</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          box(title = "Indicative Severity of Violations", status = "primary", solidHeader = TRUE, width = 12,
              plotlyOutput("integrity_consequences"))
        ),
        fluidRow(
          info_box("University Code of Conduct (Matriculation Declaration)", "
            <div class='example-box'><p>Every student promises to observe the University's Statutes and Ordinances. No member may:</p><ul>
              <li>Disrupt or impede University or College activities</li>
              <li>Impede freedom of speech or lawful assembly</li>
              <li>Occupy or use University/College property without authorisation</li>
              <li>Damage, deface or misappropriate property</li>
              <li>Endanger the safety, health or property of any member, officer or employee</li>
              <li>Engage in <strong>harassment</strong>: single or repeated unwanted conduct violating dignity or creating an intimidating, hostile, degrading, humiliating or offensive environment</li>
              <li>Use unfair means in University examinations</li>
            </ul><p>Proctorial Notices setting out this promise are published annually.</p></div>")
        )
      ),

      # ---------------------------------------------------------------- Tab 10
      tabItem(tabName = "visas",
        fluidRow(
          info_box("Student Visa Holders & Summer Placements", "
            <div class='example-box'><ul>
              <li>Your student visa is sponsored by the University; UKVI rules apply</li>
              <li>An IP or WP must be your <strong>registered credit option</strong> if you hold a student visa</li>
              <li>The University sponsors your visa until the course end date (mid-September) and must track and report placements to the International Student Office</li>
              <li>You receive <strong>four extra months</strong> of immigration permission after the course; short-term non-permanent work is allowed then, but is not part of the MBA</li>
              <li>If a host offers to extend your internship, confirm that the Summer WP is part of the MBA and that any non-MBA internship <strong>cannot start until after</strong> the course ends (applies to UK placements only)</li>
            </ul></div>", width = 6),
          info_box("Skilled Worker / Graduate Visa", "
            <div class='example-box'><ul>
              <li>Students must hold student status for the full 12 months</li>
              <li>Seek International Student Office advice <strong>before</strong> any visa application</li>
              <li>Sponsors cannot apply for a full-time work visa until you complete the course (all exams sat, all papers presented)</li>
              <li>Request a course completion letter from mbahelpdesk@jbs.cam.ac.uk</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          info_box("General Confidentiality & NDA", "
            <div class='disadvantages'><ul>
              <li>Signed in hard copy at the start of the year</li>
              <li>Hold in strict confidence any information, technology and ideas you are told in advance are confidential</li>
              <li>Do not disclose them or use them for your own or any affiliated organisation's benefit</li>
              <li>Exclusions: public domain, prior knowledge you can substantiate, independent lawful sources, government-required disclosure</li>
              <li>Remains in effect for <strong>three years</strong>; governed by <strong>English law</strong></li>
            </ul></div>", width = 6),
          info_box("US Federal Loan Recipients", "
            <div class='disadvantages'><ul>
              <li>US Department of Education restrictions apply to projects and placements in the US</li>
              <li>Time studying in the US must <strong>not exceed 25%</strong> of your programme</li>
              <li>Confirm by entering your initials on the 2024/25 cost of attendance spreadsheet</li>
              <li>Protects your Title IV Direct Loan eligibility</li>
            </ul></div>", width = 6)
        )
      ),

      # ---------------------------------------------------------------- Tab 11
      tabItem(tabName = "support",
        fluidRow(
          info_box("Student Support System", "
            <p>Support comes from your College, the CJBS MBA Office and University-wide services
            (see Handbook section 4).</p>
            <p><a href='https://www.studentwellbeing.admin.cam.ac.uk/' target='_blank'>Student Wellbeing</a> |
            <a href='https://www.careers.cam.ac.uk/' target='_blank'>University Careers Service</a></p>")
        ),
        fluidRow(
          info_box("College Support", "
            <div class='benefits'><ul>
              <li>Personal tutors</li>
              <li>Healthcare and nursing</li>
              <li>Counselling referrals</li>
              <li>Accommodation support</li>
              <li>Involved in catch-up plans and Allowances for missed assessments</li>
            </ul></div>", width = 4),
          info_box("CJBS MBA Office", "
            <div class='benefits'><ul>
              <li>Academic administration</li>
              <li>Project coordination (CVP, GCP, Summer)</li>
              <li>Absence requests and catch-up arrangements</li>
              <li>Visa and course-completion letters</li>
              <li>Study group issues</li>
            </ul></div>", width = 4),
          info_box("University Services", "
            <div class='benefits'><ul>
              <li>University Counselling Service</li>
              <li>Accessibility & Disability Resource Centre (ADRC)</li>
              <li>Student advice and mental health support</li>
              <li>International Student Office</li>
              <li>Dignity at Study and Equality, Diversity & Inclusion</li>
            </ul></div>", width = 4)
        ),
        fluidRow(
          info_box("Careers Support", "
            <div class='example-box'><ul>
              <li><strong>Careers Office:</strong> careersoffice@jbs.cam.ac.uk for job search enquiries and SIGs</li>
              <li>Career best-practice guidelines on the CJBS Careers site</li>
              <li>The Careers team has its own absenteeism policies for events</li>
              <li>Professional Development: Project and Careers Week, 4-8 November</li>
              <li>Business attire expected at careers events, in person and online</li>
            </ul></div>")
        )
      ),

      # ---------------------------------------------------------------- Tab 12
      tabItem(tabName = "policies",
        fluidRow(
          info_box("Intellectual Property (Handbook 2.5)", "
            <div class='example-box'><p>IP in material you create belongs to <strong>you</strong>, except:</p><ul>
              <li><strong>Sponsored students:</strong> the sponsor may own IP developed during sponsorship; check your agreement</li>
              <li><strong>Sponsored projects:</strong> the sponsor may own IP, as specified in the contract</li>
              <li><strong>Joint creation:</strong> you may need to assign IP to the University or place results in the public domain</li>
              <li>Disputes under clause (c) may go to the University Technology Referee (Regulation 15)</li>
              <li>Confidentiality delays for IP protection should usually not exceed <strong>three months</strong></li>
              <li>If the University takes assignment, you share in financial returns as staff do (Regulation 25)</li>
            </ul></div>", width = 6),
          info_box("Data Protection (Handbook 2.6)", "
            <div class='example-box'><ul>
              <li>Respect the confidentiality of classmates', staff and alumni personal data</li>
              <li>Never use or transfer it to third parties without <strong>written consent</strong></li>
              <li><strong>No bulk email / spamming</strong> from University servers or @cam.ac.uk addresses</li>
              <li>Your data is processed under GDPR; see the University's student data page</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          info_box("Lecture Recording (Handbook 2.7)", "
            <div class='disadvantages'><ul>
              <li>In 2024/25, recordings are made <strong>only</strong> for students with an ADRC-prescribed need or exceptional circumstances</li>
              <li>Exceptional cases (e.g. bereavement, official travel restriction, medical emergency) get <strong>short-term access</strong> with evidence</li>
              <li><strong>Not accepted:</strong> work commitments, job interviews, conferences/events, holidays, weddings</li>
              <li>To opt out of recording in participation-assessed classes, contact the programme team <strong>72 hours</strong> before</li>
              <li>Consent cannot be withdrawn retrospectively; recordings are not edited</li>
              <li><strong>Sharing recordings or excerpts is prohibited</strong> and may lead to disciplinary action</li>
            </ul></div>", width = 6),
          info_box("Copyright (Handbook 2.8)", "
            <div class='disadvantages'><ul>
              <li>All learning materials are copyright of the University/CJBS or the named authors</li>
              <li>You may access, download and print copies for this course only, and keep them for personal use</li>
              <li>Copies must include the Copyright Notice and be deleted if the University requires</li>
              <li>No copying, distribution, posting online or social media, emailing or selling without written consent</li>
              <li>Respect authors' moral rights: no distortion or derogatory treatment</li>
            </ul></div>", width = 6)
        )
      ),

      # ---------------------------------------------------------------- Tab 13
      tabItem(tabName = "groups",
        fluidRow(
          info_box("Streams", "
            <div class='benefits'><ul>
              <li>The cohort is divided into seminar streams for core teaching; streams change each term</li>
              <li><strong>Attend only your assigned stream</strong></li>
              <li>Attending the wrong stream means your attendance is <strong>not recorded</strong> (non-attendance)</li>
            </ul></div>", width = 6),
          info_box("Study Groups", "
            <div class='benefits'><ul>
              <li>Six-person groups within streams, optimised for diversity</li>
              <li>Set for Michaelmas, then revised for Lent and Easter</li>
              <li>Electives and concentrations follow the same group formats unless noted</li>
              <li>Purposes: practise effective teamwork and maximise learning</li>
              <li>Members are expected to share expertise with the group</li>
              <li>Review the Teamwork Promise each term</li>
            </ul></div>", width = 6)
        ),
        fluidRow(
          info_box("Resolving Group Issues", "
            <div class='example-box'><ol>
              <li>Use your learning to resolve the issue within the group</li>
              <li>Consult a member of teaching faculty</li>
              <li>Contact the MBA Programme Team (mbahelpdesk@jbs.cam.ac.uk)</li>
              <li>Teamwork Promise complaints can go to the Programme Director or Chair of Examiners</li>
            </ol></div>", width = 6),
          info_box("Nameplates, Badges & Online Sessions", "
            <div class='example-box'><ul>
              <li><strong>Nameplates in ALL classes</strong> all year; essential for recording participation</li>
              <li>Lost nameplate: email mbahelpdesk@jbs.cam.ac.uk</li>
              <li>Name badges use your preferred name; first replacement free, later ones charged</li>
              <li>Changing your preferred name: you pay for the replacement</li>
              <li>Online: camera on, appropriate clothing, accurate name, professional background</li>
            </ul></div>", width = 6)
        )
      ),

      # ---------------------------------------------------------------- Tab 14
      tabItem(tabName = "feedback",
        fluidRow(
          box(title = "Where to Send Feedback", status = "primary", solidHeader = TRUE, width = 6,
              DT::dataTableOutput("feedback_table")),
          info_box("The Cycle of Course Feedback", "
            <div class='example-box'><ol>
              <li>Anonymous student feedback via learn.jbs</li>
              <li>Fed to the lecturer</li>
              <li>Lecturer responds at the Teaching Committee Meeting (TCM)</li>
              <li>Class Academic Reps attend the TCM</li>
              <li>Changes reflected in course delivery</li>
            </ol>
            <p>Feedback must be respectful, constructive and about teaching and class content; breaches of the Code of Conduct will be investigated.</p></div>", width = 6)
        ),
        fluidRow(
          info_box("Academic Student Representatives (ASRs)", "
            <div class='benefits'><ul>
              <li>Elected by the class in the <strong>first half of Michaelmas Term</strong></li>
              <li>Formal role on the MBA Teaching Committee, adding context to questionnaire data</li>
              <li>Meet regularly with the Head of Programme; meeting summaries are shared with the class</li>
              <li>Contact them about courses, content, class discipline and teaching</li>
              <li>Another route: go to the Head of MBA Programme directly</li>
            </ul></div>")
        )
      ),

      # ---------------------------------------------------------------- Tab 15
      tabItem(tabName = "contact",
        fluidRow(
          box(title = "Contact Directory", status = "primary", solidHeader = TRUE, width = 12,
              DT::dataTableOutput("contacts_table"))
        ),
        fluidRow(
          info_box("Other Resources", "
            <div class='example-box'><ul>
              <li><strong>IT Services:</strong> IT Hub on SharePoint for IT and AV services</li>
              <li><strong>Facilities:</strong> room bookings, catering and study spaces via the CJBS Intranet</li>
              <li><strong>Course information:</strong> MBA Programme site and learn.jbs</li>
              <li><strong>External Examiners' reports:</strong> SharePoint</li>
              <li><strong>Student Wellbeing:</strong> <a href='https://www.studentwellbeing.admin.cam.ac.uk/' target='_blank'>studentwellbeing.admin.cam.ac.uk</a></li>
              <li><strong>Urgent personal issues:</strong> contact your College</li>
            </ul></div>")
        )
      )
    )
  )
)

# -----------------------------------------------------------------------------
# Server
# -----------------------------------------------------------------------------
server <- function(input, output, session) {

  plot_theme <- function(p, title = NULL) {
    p %>% layout(title = title, plot_bgcolor = "#FFF8DC", paper_bgcolor = "#FFF8DC")
  }
  dt_simple <- function(df, ...) {
    DT::datatable(df, rownames = FALSE, options = list(dom = "t", pageLength = 50, scrollX = TRUE, ...))
  }

  # ---- Tab 1: Course Structure
  component_summary <- reactive({
    course_data %>%
      mutate(Component = case_when(
        Code == "MBA9" ~ "CVP",
        Code == "MBA34" ~ "GCP",
        TRUE ~ Type)) %>%
      group_by(Component) %>%
      summarise(Credits = sum(Credits), .groups = "drop") %>%
      mutate(Component = recode(Component, Core = "Core Courses", Elective = "Electives",
                                Concentration = "Concentration Project", Summer = "Summer Activity")) %>%
      arrange(desc(Credits))
  })

  output$credits_chart <- renderPlotly({
    df <- component_summary()
    plot_ly(df, x = ~reorder(Component, -Credits), y = ~Credits, type = "bar",
            text = ~Credits, textposition = "outside",
            marker = list(color = c("#FF8C00", "#FFD700", "#DAA520", "#B8860B", "#F0E68C", "#DEB887"))) %>%
      layout(xaxis = list(title = ""), yaxis = list(title = "Credits")) %>%
      plot_theme("Credit Distribution (Total 123)")
  })

  output$term_credits_chart <- renderPlotly({
    df <- course_data %>%
      group_by(Term, Type) %>% summarise(Credits = sum(Credits), .groups = "drop") %>%
      mutate(Term = factor(Term, levels = c("Michaelmas", "Lent", "Easter", "Summer")))
    plot_ly(df, x = ~Term, y = ~Credits, color = ~Type, type = "bar",
            colors = c("#FF8C00", "#FFD700", "#228B22", "#B8860B", "#DEB887")) %>%
      layout(barmode = "stack", yaxis = list(title = "Credits")) %>%
      plot_theme("Credits by Term and Type")
  })

  output$credits_table <- DT::renderDataTable({
    df <- component_summary()
    df <- rbind(df, data.frame(Component = "TOTAL", Credits = sum(df$Credits)))
    dt_simple(df)
  })

  output$full_course_structure <- DT::renderDataTable({
    df <- course_data
    if (input$term_filter != "All") df <- df[df$Term == input$term_filter, ]
    DT::datatable(df, rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE))
  })

  # ---- Tab 2: Calendar
  output$year_timeline <- renderPlotly({
    terms <- data.frame(
      Term = c("Michaelmas", "Lent", "GCP", "Easter", "Summer"),
      Start = as.Date(c("2024-09-16", "2025-01-13", "2025-03-17", "2025-04-22", "2025-06-30")),
      End = as.Date(c("2024-12-13", "2025-03-14", "2025-04-18", "2025-06-20", "2025-09-12")),
      Color = c("#FF8C00", "#DAA520", "#228B22", "#FFD700", "#B8860B")
    )
    p <- plot_ly()
    for (i in seq_len(nrow(terms))) {
      p <- p %>% add_segments(x = terms$Start[i], xend = terms$End[i], y = "Terms", yend = "Terms",
                              line = list(color = terms$Color[i], width = 25),
                              name = terms$Term[i], hoverinfo = "text",
                              text = paste0(terms$Term[i], ": ", format(terms$Start[i], "%d %b %Y"),
                                            " - ", format(terms$End[i], "%d %b %Y")))
    }
    for (t in names(event_colors)) {
      ev <- calendar_events[calendar_events$Type == t, ]
      if (nrow(ev) == 0) next
      p <- p %>% add_markers(data = ev, x = ~Date, y = t, name = t,
                             marker = list(size = 12, color = event_colors[[t]]),
                             text = ~paste0(format(Date, "%d %b %Y"), ": ", Event), hoverinfo = "text")
    }
    p %>% layout(xaxis = list(title = ""), yaxis = list(title = ""),
                 legend = list(orientation = "h", y = -0.15)) %>%
      plot_theme("Academic Year 2024/25 at a Glance")
  })

  month_events <- reactive({
    month_start <- as.Date(paste0(input$month_select, "-01"))
    month_end <- month_start + months(1) - days(1)
    calendar_events[calendar_events$Date >= month_start & calendar_events$Date <= month_end, ]
  })

  output$calendar_plot <- renderPlotly({
    ev <- month_events()
    month_start <- as.Date(paste0(input$month_select, "-01"))
    title <- paste("Events for", format(month_start, "%B %Y"))
    if (nrow(ev) > 0) {
      plot_ly(ev, x = ~Date, y = ~Type, type = "scatter", mode = "markers",
              color = ~Type, colors = event_colors, marker = list(size = 16),
              text = ~paste0(format(Date, "%d %b"), ": ", Event), hoverinfo = "text") %>%
        layout(xaxis = list(title = "Date",
                            range = c(month_start - 1, month_start + months(1))),
               yaxis = list(title = "")) %>%
        plot_theme(title)
    } else {
      plot_ly() %>%
        add_annotations(x = 0.5, y = 0.5, text = "No key events this month",
                        showarrow = FALSE, xref = "paper", yref = "paper",
                        font = list(size = 18)) %>%
        layout(xaxis = list(visible = FALSE), yaxis = list(visible = FALSE)) %>%
        plot_theme(title)
    }
  })

  output$month_events_table <- DT::renderDataTable({
    ev <- month_events()
    dt_simple(data.frame(Date = format(ev$Date, "%a %d %b"), Event = ev$Event, Type = ev$Type))
  })

  output$key_dates <- DT::renderDataTable({
    df <- data.frame(Date = format(calendar_events$Date, "%a %d %b %Y"),
                     Event = calendar_events$Event, Type = calendar_events$Type)
    DT::datatable(df, rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE))
  })

  # ---- Tab 3: Term Dates
  output$selection_windows <- DT::renderDataTable({
    dt_simple(data.frame(
      Selection = c("Lent Electives", "Easter Electives", "Concentration", "Summer Activity"),
      Window = c("13-19 November 2024", "18-24 February 2025", "18-24 February 2025", "2-30 May 2025"),
      Notes = c("First come, first served; confirmed two weeks after close",
                "First come, first served; confirmed two weeks after close",
                "One concentration only; cannot be audited",
                "No changes after 11 July 2025")
    ))
  })

  # ---- Tab 4: Grades
  output$marking_standards <- DT::renderDataTable({
    dt_simple(data.frame(
      Mark = c("80%+", "70-79%", "60-69%", "50-59%", "40-49%", "Below 40%"),
      Standard = c(
        "Genuine flair and originality of an exceptional nature (qualitative) or outstandingly precise work (quantitative); comprehensive, insightful use of research",
        "Special distinguishing features in originality, depth or insight; substantially correct quantitative analysis; well written, wide reading, thorough referencing",
        "Considerable fluency with ideas and concepts; clear critical thinking and effective application to practical or hypothetical scenarios",
        "Competence with core ideas but limited critical analysis, depth or insight; generally descriptive or with significant quantitative errors; referencing less than thorough",
        "Significant shortcomings: failure to understand or reproduce concepts, or only rudimentary application; poorly referenced",
        "Chronic weaknesses in all aspects of the work")
    ))
  })

  output$gpa_conversion <- DT::renderDataTable({
    dt_simple(data.frame(
      GPA = c("4.0", "3.7", "3.3", "3.0", "2.7", "2.3", "2.0", "1.0", "0"),
      UK_Mark = c("70+", "65-69", "60-64", "55-59", "50-54", "45-49", "40-44", "35-39", "Below 35")
    ))
  })

  output$grading_scale <- renderPlotly({
    df <- data.frame(Band = factor(c("<40", "40-49", "50-59", "60-69", "70-79", "80+"),
                                   levels = c("<40", "40-49", "50-59", "60-69", "70-79", "80+")),
                     Width = c(40, 10, 10, 10, 10, 20),
                     Label = c("Chronic weakness", "Significant shortcomings", "Pass (competent)",
                               "Typical course average", "Distinguished", "Exceptional"))
    plot_ly(df, x = ~Band, y = ~Width, type = "bar", text = ~Label, textposition = "inside",
            marker = list(color = c("#DC143C", "#FF6347", "#FF8C00", "#FFD700", "#32CD32", "#228B22")),
            hoverinfo = "text") %>%
      layout(xaxis = list(title = "Mark band (%)"), yaxis = list(visible = FALSE)) %>%
      plot_theme("Cambridge Mark Bands (pass mark 50% overall)")
  })

  # ---- Tab 5: Projects
  output$projects_timeline <- renderPlotly({
    pr <- data.frame(
      Project = c("CVP", "GCP", "Concentration Project", "Summer Activity"),
      Start = as.Date(c("2024-09-16", "2025-03-17", "2025-04-22", "2025-06-30")),
      End = as.Date(c("2024-12-06", "2025-04-18", "2025-06-18", "2025-09-12")),
      Credits = c(6, 12, 6, 6),
      Color = c("#FF8C00", "#228B22", "#DAA520", "#B8860B")
    )
    p <- plot_ly()
    for (i in seq_len(nrow(pr))) {
      p <- p %>% add_segments(x = pr$Start[i], xend = pr$End[i], y = pr$Project[i], yend = pr$Project[i],
                              line = list(color = pr$Color[i], width = 20), name = pr$Project[i],
                              hoverinfo = "text",
                              text = paste0(pr$Project[i], " (", pr$Credits[i], " credits): ",
                                            format(pr$Start[i], "%d %b"), " - ", format(pr$End[i], "%d %b %Y")))
    }
    p %>% layout(showlegend = FALSE, xaxis = list(title = ""), yaxis = list(title = "")) %>%
      plot_theme("Project Timeline")
  })

  output$project_credits <- renderPlotly({
    plot_ly(labels = c("CVP", "GCP", "Concentration", "Summer"), values = c(6, 12, 6, 6), type = "pie",
            marker = list(colors = c("#FF8C00", "#228B22", "#DAA520", "#B8860B"))) %>%
      plot_theme("Project Credits (30 of 123)")
  })

  # ---- Tab 6: Electives
  output$electives_chart <- renderPlotly({
    df <- data.frame(Term = c("Lent", "Easter"), Electives = c(3, 3), Credits = c(9, 9))
    plot_ly(df, x = ~Term, y = ~Electives, type = "bar", name = "Electives",
            marker = list(color = "#FF8C00")) %>%
      add_trace(y = ~Credits, name = "Credits", marker = list(color = "#FFD700")) %>%
      layout(yaxis = list(title = "Count / Credits")) %>%
      plot_theme("Electives by Term (18 credits total)")
  })

  output$concentrations_table <- DT::renderDataTable({
    dt_simple(data.frame(
      Concentration = c("Cultural, Arts and Media Management", "Digital Transformation",
                        "Energy & Environment", "Entrepreneurship", "Finance",
                        "Healthcare Strategies", "Marketing", "Sustainable Business", "Strategy"),
      Format = rep("4 Coach Nights + group project + panel presentation", 9)
    ))
  })

  # ---- Tab 7: Summer
  output$summer_options <- DT::renderDataTable({
    dt_simple(data.frame(
      Option = c("Work Placement (Internship)", "Individual Project", "Research Paper",
                 "Case Writing", "Lean Six Sigma Green Belt", "International Business Study Trip (IBST)"),
      Description = c("Internship with a client firm, minimum 6 weeks full-time",
                      "Bespoke study for one client, minimum 6 weeks full-time",
                      "Independent research for a business audience (HBR/Sloan style)",
                      "Teaching case on an organisation's major business challenge",
                      "Process improvement certification",
                      "Study trip exploring international business"),
      Deliverable = c("Reflective report + PID", "Reflective report + PID", "Research paper",
                      "Case study", "Reflective report", "Reflective report"),
      Max_Words = rep("4,000", 6),
      Self_Sourced = c("Yes", "Yes", "N/A", "Choose organisation", "N/A", "N/A"),
      Audit_Allowed = c("No", "No", "No", "No", "Yes", "No")
    ))
  })

  # ---- Tab 8: Conduct
  output$absence_table <- DT::renderDataTable({
    dt_simple(data.frame(
      Reason = c("Health-related issues", "Medical emergencies", "Family emergencies",
                 "Certain formal job interview processes", "Conferences / networking events",
                 "Case competitions, treks, MBAT, sport", "Family engagements",
                 "Different time zones"),
      Status = c("Exceptional", "Exceptional", "Exceptional", "May be considered",
                 "Not exceptional", "Unapproved absence", "Unapproved absence", "No allowance")
    ))
  })

  # ---- Tab 9: Integrity
  output$integrity_consequences <- renderPlotly({
    df <- data.frame(
      Violation = c("Poor citation", "Undisclosed recycling", "Collusion", "Plagiarism", "Unfair means in exam"),
      Severity = c(1, 2, 3, 3, 4)
    )
    plot_ly(df, x = ~Violation, y = ~Severity, type = "bar",
            marker = list(color = c("#FFD700", "#FF8C00", "#FF6347", "#FF4500", "#DC143C"))) %>%
      layout(yaxis = list(title = "Indicative severity (1-4)"), xaxis = list(title = "")) %>%
      plot_theme("Indicative Severity (see Handbook 3.11 for actual procedures)")
  })

  # ---- Tab 14: Feedback
  output$feedback_table <- DT::renderDataTable({
    dt_simple(data.frame(
      Situation = c("Comment on specific elements of a class", "Feedback on a whole course",
                    "A group shares a view", "Another route"),
      Route = c("Talk to the lecturer or staff member as soon as you can",
                "Anonymous feedback form on learn.jbs after every course",
                "Share with your Class Academic Representatives",
                "Go to the Head of MBA Programme")
    ))
  })

  # ---- Tab 15: Contacts
  output$contacts_table <- DT::renderDataTable({
    dt_simple(data.frame(
      Contact = c("MBA Programme Office (Helpdesk)", "MBA Assessment", "MBA Projects Team",
                  "Careers Office", "Timetabling Help"),
      Email = c("mbahelpdesk@jbs.cam.ac.uk", "mba-assessment@jbs.cam.ac.uk", "mbaprojects@jbs.cam.ac.uk",
                "careersoffice@jbs.cam.ac.uk", "timetablinghelp@jbs.cam.ac.uk"),
      Use_For = c("Any course-related issue, absences, visa and completion letters, nameplates, study groups",
                  "Specific concerns about assessment",
                  "CVP, GCP and Summer project queries, PID scope changes",
                  "Career and job search enquiries, SIGs",
                  "Technical issues with your timetable")
    ))
  })
}

# -----------------------------------------------------------------------------
# Run
# -----------------------------------------------------------------------------
shinyApp(ui = ui, server = server)
