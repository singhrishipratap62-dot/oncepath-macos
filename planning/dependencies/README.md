# Dependency graph

Edges point from prerequisite to dependent. [CSV](edges.csv) contains every edge. An earliest wave assumes unlimited agents, immediate access and no duration differences. The sprint schedules enforce real lane limits and barriers. Every G node is a serial review. Only A01–A03 have no predecessor. All work still requires authorization.

## Longest paths

**MVP** at midpoint engineering times, 27.8 agent hours excluding human checks, waits and rework.

A01 → A04 → A06 → A09 → G01 → B03 → B06 → B09 → B08 → B10 → B11 → G02 → C09 → C10 → C11 → C12 → C13 → G03 → D01 → D07 → D09 → D10 → G04 → F05 → F07 → F08 → F11 → F12 → F13 → G05 → V02 → V06 → V07 → V08 → V09 → V10 → V11 → V13 → G06

**Entire exploratory graph** at midpoint engineering times, 35.4 agent hours excluding human checks, waits and rework.

A01 → A04 → A06 → A09 → G01 → B03 → B06 → B09 → B08 → B10 → B11 → G02 → C09 → C10 → C11 → C12 → C13 → G03 → D01 → D07 → D09 → D10 → G04 → F05 → F07 → F08 → F11 → F12 → F13 → G05 → V02 → V06 → V07 → V08 → V09 → V10 → V11 → V13 → G06 → Q02 → Q04 → Q06 → Q07 → Q08 → Q09 → Q10 → Q11 → Q14 → Q15 → Q16

These are representative longest chains. Ties can create additional critical branches. Qualifying hardware, serial UI tests, human review and provider approvals can dominate elapsed time.

## Full adjacency list

| ID | Wave | Requires | Unlocks | Additional gate |
|---|---:|---|---|---|
| A01 | 1 | — | A04, A05, A10 | — |
| A02 | 1 | — | A10, G01 | — |
| A03 | 1 | — | G01 | — |
| A04 | 2 | A01 | A06 | — |
| A05 | 2 | A01 | A07, A08 | — |
| A06 | 3 | A04 | A09 | — |
| A07 | 3 | A05 | G01 | Founder-operated disposable Mac and one-window chooser |
| A08 | 3 | A05 | G01 | Eligible Mac with existing local assets and authorized offline test |
| A09 | 4 | A06 | G01 | — |
| A10 | 2 | A01, A02 | G01, V06 | — |
| G01 | 5 | A02, A03, A07, A08, A09, A10 | B01, B02, B03, B04 | Founder reviews unsupported OS, picker or model findings |
| B01 | 6 | G01 | B07 | — |
| B02 | 6 | G01 | B07 | — |
| B03 | 6 | G01 | B06, B08 | — |
| B04 | 6 | G01 | B05 | Test keychain access only in a disposable local account |
| B05 | 7 | B04 | B09 | — |
| B06 | 7 | B03 | B09, B12 | — |
| B07 | 7 | B01, B02 | B08 | — |
| B09 | 8 | B05, B06 | B08, B10 | — |
| B08 | 9 | B03, B07, B09 | B10 | — |
| B10 | 10 | B08, B09 | B11, B13 | — |
| B11 | 11 | B10 | G02 | — |
| B12 | 8 | B06 | G02 | — |
| B13 | 11 | B10 | G02 | — |
| G02 | 12 | B11, B12, B13 | C01, C02, C03, C08, C09 | Independent review of privileged paths |
| C01 | 13 | G02 | C04 | — |
| C02 | 13 | G02 | C05 | Disposable Mac with user-operated picker |
| C03 | 13 | G02 | C06, C07 | — |
| C04 | 14 | C01 | C06 | — |
| C05 | 14 | C02 | C06 | — |
| C06 | 15 | C03, C04, C05 | C14 | — |
| C07 | 14 | C03 | C12 | — |
| C08 | 13 | G02 | C11 | — |
| C09 | 13 | G02 | C10 | — |
| C10 | 14 | C09 | C11 | — |
| C11 | 15 | C08, C10 | C12 | — |
| C12 | 16 | C07, C11 | C13, C14 | — |
| C13 | 17 | C12 | G03 | — |
| C14 | 17 | C06, C12 | G03 | — |
| G03 | 18 | C13, C14 | D01, D02, D03, D04, D05, D06 | Eligible local hardware and approved synthetic window selection |
| D01 | 19 | G03 | D07, D08 | — |
| D02 | 19 | G03 | D09 | — |
| D03 | 19 | G03 | D09 | — |
| D04 | 19 | G03 | D09 | — |
| D05 | 19 | G03 | D09 | — |
| D06 | 19 | G03 | D09 | — |
| D07 | 20 | D01 | D09 | — |
| D08 | 20 | D01 | D09 | — |
| D09 | 21 | D02, D03, D04, D05, D06, D07, D08 | D10 | Founder-operated isolated test session |
| D10 | 22 | D09 | G04 | Founder verifies native UI on test Mac |
| G04 | 23 | D10 | F01, F05 | Founder accepts private first-run demo only |
| F01 | 24 | G04 | F02, F03, F04 | — |
| F02 | 25 | F01 | F09, F10 | — |
| F03 | 25 | F01 | F10 | — |
| F04 | 25 | F01 | F09, F10 | — |
| F05 | 24 | G04 | F06, F07, F09 | — |
| F06 | 25 | F05 | F11 | — |
| F07 | 25 | F05 | F08 | — |
| F08 | 26 | F07 | F11 | — |
| F09 | 26 | F02, F04, F05 | F12 | — |
| F10 | 26 | F02, F03, F04 | F12 | — |
| F11 | 27 | F06, F08 | F12 | — |
| F12 | 28 | F09, F10, F11 | F13 | — |
| F13 | 29 | F12 | G05 | Disposable local keychain and approved rebuild |
| G05 | 30 | F13 | V02, V03, V04, V05, V12 | Founder reviews private candidate and hardware matrix |
| V02 | 31 | G05 | V06 | — |
| V03 | 31 | G05 | V06 | — |
| V04 | 31 | G05 | V07, V13 | — |
| V05 | 31 | G05 | V07, V13 | — |
| V06 | 32 | A10, V02, V03 | V07 | — |
| V07 | 33 | V04, V05, V06 | V08 | Founder supplies eligible isolated reference Mac and reviews each write |
| V08 | 34 | V07 | V09 | Borrowed consenting boundary Mac or founder-approved supported matrix |
| V09 | 35 | V08 | V10 | Founder measures clean release builds on approved hardware |
| V10 | 36 | V09 | V11 | Consenting local operator and available baseline apps |
| V11 | 37 | V10 | V13 | Clean Mac account, no real credentials or personal store |
| V12 | 31 | G05 | V13 | — |
| V13 | 38 | V04, V05, V11, V12 | G06 | Independent reviewer and founder triage |
| G06 | 39 | V13 | E01, E09, E15, E29, E35, E39, E44, E46, E48, Q01, Q02, L01, L02 | Founder accepts ready candidate or records a hold |
| E01 | 40 | G06 | E02, E03 | Founder approves inert workflow sharing scope and threat review |
| E02 | 41 | E01 | E04 | — |
| E03 | 41 | E01 | E04 | — |
| E04 | 42 | E02, E03 | E05, E06 | — |
| E05 | 43 | E04 | E08 | — |
| E06 | 43 | E04 | E07, E28 | — |
| E07 | 44 | E06 | E08 | — |
| E08 | 45 | E05, E07 | E45 | — |
| E09 | 40 | G06 | E10 | Founder approves a separate local voice scope and updated privacy notice |
| E10 | 41 | E09 | E11 | — |
| E11 | 42 | E10 | E12 | Tester consents to microphone testing with synthetic speech in a clean account |
| E12 | 43 | E11 | E13 | — |
| E13 | 44 | E12 | E14 | — |
| E14 | 45 | E13 | — | Tester authorizes the offline speech cohort on the supported Mac profile |
| E15 | 40 | G06 | E16 | Founder selects the fixture and authorizes an isolated accessibility study |
| E16 | 41 | E15 | E17, E18 | Tester approves Accessibility in the disposable fixture account |
| E17 | 42 | E16 | E19, E25 | — |
| E18 | 42 | E16 | E19 | Tester explicitly approves only required event-monitoring permissions on the isolated Mac |
| E19 | 43 | E17, E18 | E20 | Founder approves the reversible fixture effect after takeover review |
| E20 | 44 | E19 | E21 | — |
| E21 | 45 | E20 | E22, E23 | — |
| E22 | 46 | E21 | E24 | Tester authorizes the pointer trial on a dedicated unlocked test desktop |
| E23 | 46 | E21 | E24 | Tester authorizes the keyboard trial in a disposable fixture |
| E24 | 47 | E22, E23 | — | Founder reviews the isolated trial before considering real application support |
| E25 | 43 | E17 | E26 | Founder approves the demonstration event allowlist and retention boundary |
| E26 | 44 | E25 | E27 | — |
| E27 | 45 | E26 | E28 | — |
| E28 | 46 | E27, E06 | — | — |
| E29 | 40 | G06 | E30 | Founder approves the expanded memory categories and retention periods |
| E30 | 41 | E29 | E31 | — |
| E31 | 42 | E30 | E32 | — |
| E32 | 43 | E31 | E33 | Founder approves opt-in excerpt storage and deletion policy |
| E33 | 44 | E32 | E34 | — |
| E34 | 45 | E33 | — | — |
| E35 | 40 | G06 | E36 | Founder approves the non-effectful scheduled pilot |
| E36 | 41 | E35 | E37 | — |
| E37 | 42 | E36 | E38 | — |
| E38 | 43 | E37 | — | — |
| E39 | 40 | G06 | E40 | Founder approves an isolated tool study with no live servers or scripts |
| E40 | 41 | E39 | E41, E42 | — |
| E41 | 42 | E40 | E43 | — |
| E42 | 42 | E40 | E43 | — |
| E43 | 43 | E41, E42 | — | — |
| E44 | 40 | G06 | — | — |
| E45 | 46 | E08 | — | — |
| E46 | 40 | G06 | E47 | — |
| E47 | 41 | E46 | — | Founder supplies consented aggregate pilot evidence or confirms that no evidence exists |
| E48 | 40 | G06 | — | — |
| Q01 | 40 | G06 | Q06, Q14, Q20 | — |
| Q02 | 40 | G06 | Q03, Q04 | — |
| Q03 | 41 | Q02 | Q05, Q08 | — |
| Q04 | 41 | Q02 | Q06, Q21 | — |
| Q05 | 42 | Q03 | Q13, Q17 | — |
| Q06 | 42 | Q01, Q04 | Q07 | — |
| Q07 | 43 | Q06 | Q08 | — |
| Q08 | 44 | Q03, Q07 | Q09 | — |
| Q09 | 45 | Q08 | Q10, Q12 | Approve verifier license and audited pinned dependency through a separate integration change before real token validation |
| Q10 | 46 | Q09 | Q11 | — |
| Q11 | 47 | Q10 | Q14 | — |
| Q12 | 46 | Q09 | Q13, Q14 | — |
| Q13 | 47 | Q05, Q12 | Q15 | — |
| Q14 | 48 | Q01, Q11, Q12 | Q15 | — |
| Q15 | 49 | Q13, Q14 | Q16 | — |
| Q16 | 50 | Q15 | — | Founder verifies eligible distribution, reviewed verifier, privacy notice, real account, exact synthetic transmission and any spending limit before live use |
| Q17 | 43 | Q05 | Q18, Q21, Q28, Q31 | — |
| Q18 | 44 | Q17 | Q19 | — |
| Q19 | 45 | Q18 | Q32 | — |
| Q20 | 41 | Q01 | Q21, Q28, Q30 | — |
| Q21 | 44 | Q04, Q17, Q20 | Q22, Q23, Q24, Q25, Q26 | — |
| Q22 | 45 | Q21 | Q32 | — |
| Q23 | 45 | Q21 | Q32 | — |
| Q24 | 45 | Q21 | Q32 | — |
| Q25 | 45 | Q21 | Q32 | — |
| Q26 | 45 | Q21 | Q27 | — |
| Q27 | 46 | Q26 | Q32 | — |
| Q28 | 44 | Q17, Q20 | Q29 | — |
| Q29 | 45 | Q28 | Q32 | — |
| Q30 | 42 | Q20 | Q31 | — |
| Q31 | 44 | Q17, Q30 | Q32 | — |
| Q32 | 47 | Q19, Q22, Q23, Q24, Q25, Q27, Q29, Q31 | — | Founder approves each selected provider, eligible account or licensed local model, exact synthetic input and any spending limit before a live trial |
| L01 | 40 | G06 | L03 | Founder specifies candidate revision and review scope |
| L02 | 40 | G06 | L03 | — |
| L03 | 41 | L01, L02 | L04 | Founder approves the exact audience, access method and contact route independently |
| L04 | 42 | L03 | L05 | Founder supplies anonymized aggregate outcomes from an approved pilot |
| L05 | 43 | L04 | L06, L07 | Founder supplies authorized synthetic demonstration material for review only |
| L06 | 44 | L05 | L08 | — |
| L07 | 44 | L05 | L08 | — |
| L08 | 45 | L06, L07 | — | Independent founder review of the exact public scope and materials |
