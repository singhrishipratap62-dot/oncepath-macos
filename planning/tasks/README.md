# Work register

Open a task ID for the complete card and paste-ready prompt. Each task needs founder authorization for its scope. Check project-state for live assignments. Tier depends on demonstrated coding capability. The registry’s models are examples. See [model selection](../model-allocation/README.md). The board tracks completion.

Task IDs refer to cards. In acceptance tests B01–B10 and F01–F10 also name synthetic benchmark cases and injected faults in benchmarks/cases.json. Use only the Requires column for task dependencies.


| Task | Objective | Priority | Tier | Requires | Agent min | Human min |
|---|---|---|---|---|---:|---:|
| [A01](cards/A01.md) | Declare the SwiftPM target graph | P0 | T2 | None | 25–45 | 4–10 |
| [A02](cards/A02.md) | Validate synthetic case definitions | P0 | T2 | None | 25–45 | 4–10 |
| [A03](cards/A03.md) | Freeze the denial matrix | P0 | T1 | None | 25–45 | 8–18 |
| [A04](cards/A04.md) | Define immutable value types | P0 | T1 | A01 | 25–45 | 8–18 |
| [A05](cards/A05.md) | Assemble a stable local app bundle | P0 | T2 | A01 | 25–45 | 4–10 |
| [A06](cards/A06.md) | Freeze protocol signatures | P0 | T1 | A04 | 25–45 | 8–18 |
| [A07](cards/A07.md) | Validate one-window identity feasibility | P0 | T1 | A05 | 25–45 | 20–45 |
| [A08](cards/A08.md) | Check on-device model readiness | P0 | T1 | A05 | 25–45 | 15–30 |
| [A09](cards/A09.md) | Build deterministic port doubles | P0 | T2 | A06 | 25–45 | 4–10 |
| [A10](cards/A10.md) | Generate synthetic images | P0 | T2 | A01, A02 | 25–45 | 4–10 |
| [G01](cards/G01.md) | Review platform feasibility and interfaces | P0 | T1 | A02, A03, A07, A08, A09, A10 | 25–45 | 20–45 |
| [B01](cards/B01.md) | Intersect capabilities and user restrictions | P0 | T1 | G01 | 25–45 | 8–18 |
| [B02](cards/B02.md) | Linearize Stop and effect admission | P0 | T1 | G01 | 25–45 | 8–18 |
| [B03](cards/B03.md) | Constrain output directories | P0 | T1 | G01 | 25–45 | 8–18 |
| [B04](cards/B04.md) | Manage one non-sync encryption key | P0 | T1 | G01 | 25–45 | 20–45 |
| [B05](cards/B05.md) | Protect sensitive fields | P0 | T1 | B04 | 25–45 | 8–18 |
| [B06](cards/B06.md) | Create a transactional SQLite boundary | P0 | T1 | B03 | 45–75 | 8–18 |
| [B07](cards/B07.md) | Bind approval to reviewed bytes | P0 | T1 | B01, B02 | 25–45 | 8–18 |
| [B09](cards/B09.md) | Persist minimal crash intent | P0 | T1 | B05, B06 | 25–45 | 8–18 |
| [B08](cards/B08.md) | Stage bytes privately after approval | P0 | T1 | B03, B07, B09 | 25–45 | 8–18 |
| [B10](cards/B10.md) | Commit one exclusive publication | P0 | T1 | B08, B09 | 45–75 | 8–18 |
| [B11](cards/B11.md) | Reconcile uncertain exits | P0 | T1 | B10 | 25–45 | 8–18 |
| [B12](cards/B12.md) | Record sanitized outcomes | P0 | T2 | B06 | 25–45 | 4–10 |
| [B13](cards/B13.md) | Constrain optional Finder reveal | P0 | T1 | B10 | 25–45 | 8–18 |
| [G02](cards/G02.md) | Review effect safety under interruption | P0 | T1 | B11, B12, B13 | 45–75 | 20–45 |
| [C01](cards/C01.md) | Admit only selected local stills | P0 | T1 | G02 | 25–45 | 8–18 |
| [C02](cards/C02.md) | Scope the system chooser | P0 | T1 | G02 | 25–45 | 20–45 |
| [C03](cards/C03.md) | Map evidence rectangles | P0 | T2 | G02 | 25–45 | 4–10 |
| [C04](cards/C04.md) | Bound image memory before decode | P0 | T1 | C01 | 25–45 | 8–18 |
| [C05](cards/C05.md) | Acquire one indicated frame | P0 | T1 | C02 | 25–45 | 8–18 |
| [C06](cards/C06.md) | Recognize English source lines | P0 | T2 | C03, C04, C05 | 25–45 | 4–10 |
| [C07](cards/C07.md) | Order and flag evidence | P0 | T2 | C03 | 25–45 | 4–10 |
| [C08](cards/C08.md) | Extract exact labeled candidates | P0 | T2 | G02 | 25–45 | 4–10 |
| [C09](cards/C09.md) | Map typed intent with the OS model | P0 | T1 | G02 | 25–45 | 8–18 |
| [C10](cards/C10.md) | Request bounded evidence assignments | P0 | T1 | C09 | 25–45 | 8–18 |
| [C11](cards/C11.md) | Validate model output independently | P0 | T1 | C08, C10 | 25–45 | 8–18 |
| [C12](cards/C12.md) | Reduce explicit review edits | P0 | T2 | C07, C11 | 25–45 | 4–10 |
| [C13](cards/C13.md) | Render the approved plaintext | P0 | T2 | C12 | 25–45 | 4–10 |
| [C14](cards/C14.md) | Join evidence into a reviewable draft | P0 | T1 | C06, C12 | 25–45 | 8–18 |
| [G03](cards/G03.md) | Check extraction feasibility | P0 | T1 | C13, C14 | 25–45 | 20–45 |
| [D01](cards/D01.md) | Implement the run state machine | P0 | T1 | G03 | 45–75 | 8–18 |
| [D02](cards/D02.md) | Build floating input and mode controls | P0 | T2 | G03 | 25–45 | 4–10 |
| [D03](cards/D03.md) | Build evidence review | P0 | T2 | G03 | 25–45 | 4–10 |
| [D04](cards/D04.md) | Guide a read-only review | P0 | T2 | G03 | 25–45 | 4–10 |
| [D05](cards/D05.md) | Display authoritative preview | P0 | T1 | G03 | 25–45 | 8–18 |
| [D06](cards/D06.md) | Expose local modes and controls | P0 | T2 | G03 | 25–45 | 4–10 |
| [D07](cards/D07.md) | Unify cancellation and cleanup | P0 | T1 | D01 | 25–45 | 8–18 |
| [D08](cards/D08.md) | Explain actual outcomes | P0 | T2 | D01 | 25–45 | 4–10 |
| [D09](cards/D09.md) | Connect app entry and lifecycle | P0 | T1 | D02, D03, D04, D05, D06, D07, D08 | 45–75 | 20–45 |
| [D10](cards/D10.md) | Check keyboard and display behavior | P0 | T2 | D09 | 25–45 | 30–60 |
| [G04](cards/G04.md) | Review private first-run demo | P0 | T1 | D10 | 25–45 | 20–45 |
| [F01](cards/F01.md) | Validate version-one recipes | P0 | T1 | G04 | 25–45 | 8–18 |
| [F02](cards/F02.md) | Compile a verified procedure | P0 | T1 | F01 | 25–45 | 8–18 |
| [F03](cards/F03.md) | Curate two bundled recipes | P0 | T2 | F01 | 25–45 | 4–10 |
| [F04](cards/F04.md) | Version saved workflows | P0 | T1 | F01 | 25–45 | 8–18 |
| [F05](cards/F05.md) | Scope explicit grouping memory | P0 | T1 | G04 | 25–45 | 8–18 |
| [F06](cards/F06.md) | Review preference export | P0 | T1 | F05 | 25–45 | 8–18 |
| [F07](cards/F07.md) | Count eligible repetitions | P0 | T1 | F05 | 25–45 | 8–18 |
| [F08](cards/F08.md) | Explain or suppress suggestions | P0 | T1 | F07 | 25–45 | 8–18 |
| [F09](cards/F09.md) | Rebind a fresh replay | P0 | T1 | F02, F04, F05 | 25–45 | 8–18 |
| [F10](cards/F10.md) | Display and edit recipe cards | P0 | T2 | F02, F03, F04 | 25–45 | 4–10 |
| [F11](cards/F11.md) | Add inspectable memory controls | P0 | T2 | F06, F08 | 25–45 | 4–10 |
| [F12](cards/F12.md) | Integrate save and supervised replay | P0 | T1 | F09, F10, F11 | 25–45 | 8–18 |
| [F13](cards/F13.md) | Verify erasure across restart | P0 | T1 | F12 | 25–45 | 20–45 |
| [G05](cards/G05.md) | Approve the candidate for qualification | P0 | T1 | F13 | 25–45 | 20–45 |
| [V02](cards/V02.md) | Compute correctness from independent truth | P0 | T2 | G05 | 25–45 | 4–10 |
| [V03](cards/V03.md) | Summarize timings and resource budgets | P0 | T2 | G05 | 25–45 | 4–10 |
| [V04](cards/V04.md) | Exercise adversarial data and permission boundaries | P0 | T1 | G05 | 45–75 | 8–18 |
| [V05](cards/V05.md) | Stress cancellation boundaries | P0 | T1 | G05 | 25–45 | 8–18 |
| [V06](cards/V06.md) | Drive eligible benchmark runs | P0 | T2 | A10, V02, V03 | 45–75 | 4–10 |
| [V07](cards/V07.md) | Measure reference correctness | P0 | T2 | V04, V05, V06 | 45–75 | 240–420 |
| [V08](cards/V08.md) | Measure minimum profile correctness | P0 | T2 | V07 | 45–75 | 240–420 |
| [V09](cards/V09.md) | Profile end-to-end costs | P0 | T2 | V08 | 45–75 | 120–240 |
| [V10](cards/V10.md) | Compare repeat work | P0 | T2 | V09 | 45–75 | 90–180 |
| [V11](cards/V11.md) | Rehearse install and recovery | P0 | T1 | V10 | 45–75 | 75–150 |
| [V12](cards/V12.md) | Prepare unpublished beta materials | P0 | T2 | G05 | 25–45 | 4–10 |
| [V13](cards/V13.md) | Review release evidence independently | P0 | T1 | V04, V05, V11, V12 | 45–75 | 60–120 |
| [G06](cards/G06.md) | Decide private beta readiness | P0 | T1 | V13 | 25–45 | 20–45 |
| [E01](cards/E01.md) | Freeze an inert recipe interchange format | P1 | T1 | G06 | 25–45 | 20–45 |
| [E02](cards/E02.md) | Serialize only portable recipe fields | P1 | T2 | E01 | 25–45 | 4–10 |
| [E03](cards/E03.md) | Reject ambiguous or active recipe data | P1 | T1 | E01 | 45–75 | 8–18 |
| [E04](cards/E04.md) | Bind exchange to local file boundaries | P1 | T1 | E02, E03 | 25–45 | 8–18 |
| [E05](cards/E05.md) | Preview a recipe before local sharing | P1 | T2 | E04 | 25–45 | 4–10 |
| [E06](cards/E06.md) | Simulate an imported recipe without effects | P1 | T1 | E04 | 25–45 | 8–18 |
| [E07](cards/E07.md) | Save reviewed imports as disabled Community entries | P1 | T1 | E06 | 25–45 | 8–18 |
| [E08](cards/E08.md) | Connect Community review to the library | P1 | T2 | E05, E07 | 25–45 | 4–10 |
| [E09](cards/E09.md) | Validate local speech feasibility | P1 | T1 | G06 | 25–45 | 20–45 |
| [E10](cards/E10.md) | Fence voice capture by user gesture | P1 | T1 | E09 | 25–45 | 8–18 |
| [E11](cards/E11.md) | Limit microphone access to an active hold | P1 | T1 | E10 | 45–75 | 20–45 |
| [E12](cards/E12.md) | Transcribe locally or return to typing | P1 | T1 | E11 | 25–45 | 8–18 |
| [E13](cards/E13.md) | Review dictated text before use | P1 | T2 | E12 | 25–45 | 4–10 |
| [E14](cards/E14.md) | Qualify offline voice responsiveness | P1 | T2 | E13 | 25–45 | 20–45 |
| [E15](cards/E15.md) | Scope the first accessibility trial | P2 | T1 | G06 | 25–45 | 20–45 |
| [E16](cards/E16.md) | Resolve one authorized AX target | P2 | T1 | E15 | 45–75 | 20–45 |
| [E17](cards/E17.md) | Highlight the guide target without input | P2 | T2 | E16 | 25–45 | 4–10 |
| [E18](cards/E18.md) | Require an independent global stop for control | P2 | T1 | E16 | 45–75 | 20–45 |
| [E19](cards/E19.md) | Authorize a single bounded desktop effect | P2 | T1 | E17, E18 | 25–45 | 20–45 |
| [E20](cards/E20.md) | Verify an AX toggle before claiming completion | P2 | T1 | E19 | 25–45 | 8–18 |
| [E21](cards/E21.md) | Gate fallback on fresh display geometry | P2 | T1 | E20 | 25–45 | 8–18 |
| [E22](cards/E22.md) | Trial one supervised visual click | P2 | T1 | E21 | 45–75 | 20–45 |
| [E23](cards/E23.md) | Trial one focus-navigation keystroke | P2 | T1 | E21 | 25–45 | 20–45 |
| [E24](cards/E24.md) | Review control before expanding app support | P2 | T1 | E22, E23 | 25–45 | 20–45 |
| [E25](cards/E25.md) | Limit demonstration learning to an explicit session | P2 | T1 | E17 | 25–45 | 20–45 |
| [E26](cards/E26.md) | Show exactly what a demonstration records | P2 | T2 | E25 | 25–45 | 4–10 |
| [E27](cards/E27.md) | Translate a supervised demonstration into slots | P2 | T1 | E26 | 45–75 | 8–18 |
| [E28](cards/E28.md) | Require a fresh validation run before save | P2 | T2 | E27, E06 | 25–45 | 4–10 |
| [E29](cards/E29.md) | Resolve approved correction preferences | P2 | T1 | G06 | 25–45 | 20–45 |
| [E30](cards/E30.md) | Persist only explicit scoped corrections | P2 | T1 | E29 | 45–75 | 8–18 |
| [E31](cards/E31.md) | Review and forget learned corrections | P2 | T2 | E30 | 25–45 | 4–10 |
| [E32](cards/E32.md) | Retain selected conversation excerpts separately | P2 | T1 | E31 | 45–75 | 20–45 |
| [E33](cards/E33.md) | Search approved material within one project | P2 | T1 | E32 | 25–45 | 8–18 |
| [E34](cards/E34.md) | Present searchable history with explicit reuse | P2 | T2 | E33 | 25–45 | 4–10 |
| [E35](cards/E35.md) | Bound a headless recurrence pilot | P2 | T1 | G06 | 25–45 | 20–45 |
| [E36](cards/E36.md) | Calculate recurring opportunities without catch-up | P2 | T1 | E35 | 25–45 | 8–18 |
| [E37](cards/E37.md) | Run only an authorized local health check | P2 | T1 | E36 | 45–75 | 8–18 |
| [E38](cards/E38.md) | Expose schedule consent and pause controls | P2 | T2 | E37 | 25–45 | 4–10 |
| [E39](cards/E39.md) | Define a restricted tool broker contract | P2 | T1 | G06 | 25–45 | 20–45 |
| [E40](cards/E40.md) | Validate approved tool manifests as inert data | P2 | T1 | E39 | 25–45 | 8–18 |
| [E41](cards/E41.md) | Exercise MCP mediation with a fake transport | P2 | T1 | E40 | 45–75 | 8–18 |
| [E42](cards/E42.md) | Model a fixed reviewed script invocation | P2 | T1 | E40 | 25–45 | 8–18 |
| [E43](cards/E43.md) | Assess out-of-process extension isolation | P3 | T1 | E41, E42 | 25–45 | 8–18 |
| [E44](cards/E44.md) | Map portable contracts to Windows APIs | P3 | T1 | G06 | 45–75 | 8–18 |
| [E45](cards/E45.md) | Study a signed recipe catalog without hosting it | P3 | T1 | E08 | 25–45 | 8–18 |
| [E46](cards/E46.md) | Bound optional hosted service risks | P3 | T1 | G06 | 25–45 | 8–18 |
| [E47](cards/E47.md) | Evaluate whether a hosted pilot is warranted | P3 | T2 | E46 | 25–45 | 20–45 |
| [E48](cards/E48.md) | Plan a separately funded notarized release | P2 | T1 | G06 | 25–45 | 8–18 |
| [Q01](cards/Q01.md) | Recheck ChatGPT distribution eligibility | P1 | T1 | G06 | 25–45 | 8–18 |
| [Q02](cards/Q02.md) | Describe optional planner capabilities | P1 | T2 | G06 | 25–45 | 4–10 |
| [Q03](cards/Q03.md) | Constrain provider HTTP transport | P1 | T1 | Q02 | 45–75 | 8–18 |
| [Q04](cards/Q04.md) | Scope provider credentials in Keychain | P1 | T1 | Q02 | 45–75 | 8–18 |
| [Q05](cards/Q05.md) | Bind consent to outbound data | P1 | T1 | Q03 | 25–45 | 8–18 |
| [Q06](cards/Q06.md) | Construct a ChatGPT sign-in attempt | P1 | T1 | Q01, Q04 | 25–45 | 8–18 |
| [Q07](cards/Q07.md) | Validate a single local callback | P1 | T1 | Q06 | 25–45 | 8–18 |
| [Q08](cards/Q08.md) | Exchange one validated authorization code | P1 | T1 | Q03, Q07 | 25–45 | 8–18 |
| [Q09](cards/Q09.md) | Verify ChatGPT identity and scopes | P1 | T1 | Q08 | 45–75 | 20–45 |
| [Q10](cards/Q10.md) | Serialize ChatGPT token refresh | P1 | T1 | Q09 | 25–45 | 8–18 |
| [Q11](cards/Q11.md) | Revoke ChatGPT sessions safely | P1 | T1 | Q10 | 25–45 | 8–18 |
| [Q12](cards/Q12.md) | Scope the ChatGPT model list | P1 | T2 | Q09 | 25–45 | 4–10 |
| [Q13](cards/Q13.md) | Validate eligible Responses streams | P1 | T1 | Q05, Q12 | 45–75 | 8–18 |
| [Q14](cards/Q14.md) | Show plan status and disconnect actions | P1 | T2 | Q01, Q11, Q12 | 25–45 | 4–10 |
| [Q15](cards/Q15.md) | Exercise a complete simulated ChatGPT session | P1 | T1 | Q13, Q14 | 45–75 | 8–18 |
| [Q16](cards/Q16.md) | Record a gated ChatGPT smoke decision | P1 | T1 | Q15 | 25–45 | 20–45 |
| [Q17](cards/Q17.md) | Rank eligible model routes | P2 | T1 | Q05 | 25–45 | 8–18 |
| [Q18](cards/Q18.md) | Rebuild context on model change | P2 | T1 | Q17 | 25–45 | 8–18 |
| [Q19](cards/Q19.md) | Review manual or automatic provider choice | P2 | T2 | Q18 | 25–45 | 4–10 |
| [Q20](cards/Q20.md) | Define provider admission evidence | P2 | T1 | Q01 | 25–45 | 8–18 |
| [Q21](cards/Q21.md) | Isolate user-managed developer keys | P2 | T1 | Q04, Q17, Q20 | 25–45 | 8–18 |
| [Q22](cards/Q22.md) | Test separate OpenAI API billing | P2 | T1 | Q21 | 25–45 | 8–18 |
| [Q23](cards/Q23.md) | Check a compatible API profile | P2 | T1 | Q21 | 25–45 | 8–18 |
| [Q24](cards/Q24.md) | Map a simulated Claude Messages exchange | P2 | T2 | Q21 | 25–45 | 4–10 |
| [Q25](cards/Q25.md) | Map a simulated Gemini request | P2 | T2 | Q21 | 25–45 | 4–10 |
| [Q26](cards/Q26.md) | Pin an OpenRouter upstream | P2 | T1 | Q21 | 25–45 | 8–18 |
| [Q27](cards/Q27.md) | Prototype OpenRouter PKCE authorization | P2 | T1 | Q26 | 45–75 | 8–18 |
| [Q28](cards/Q28.md) | Check local Ollama isolation | P2 | T1 | Q17, Q20 | 25–45 | 8–18 |
| [Q29](cards/Q29.md) | Evaluate structured Ollama proposals | P2 | T2 | Q28 | 25–45 | 4–10 |
| [Q30](cards/Q30.md) | Assess MLX packaging and model provenance | P3 | T1 | Q20 | 25–45 | 8–18 |
| [Q31](cards/Q31.md) | Prototype local MLX lifecycle boundaries | P3 | T1 | Q17, Q30 | 45–75 | 8–18 |
| [Q32](cards/Q32.md) | Audit adapter readiness before live testing | P3 | T1 | Q19, Q22, Q23, Q24, Q25, Q27, Q29, Q31 | 25–45 | 20–45 |
| [L01](cards/L01.md) | Audit the candidate for confidential material | P1 | T1 | G06 | 25–45 | 20–45 |
| [L02](cards/L02.md) | Prepare an invitation-only study kit | P1 | T2 | G06 | 25–45 | 4–10 |
| [L03](cards/L03.md) | Check pilot access and reporting readiness | P1 | T1 | L01, L02 | 25–45 | 20–45 |
| [L04](cards/L04.md) | Evaluate voluntary reuse and comprehension | P1 | T2 | L03 | 25–45 | 20–45 |
| [L05](cards/L05.md) | Review a genuine two-run demonstration | P1 | T2 | L04 | 25–45 | 20–45 |
| [L06](cards/L06.md) | Prepare GitHub beta release notes | P1 | T2 | L05 | 25–45 | 4–10 |
| [L07](cards/L07.md) | Draft the launch post and replies | P1 | T2 | L05 | 15–25 | 4–10 |
| [L08](cards/L08.md) | Record a public-release decision | P1 | T1 | L06, L07 | 25–45 | 20–45 |
