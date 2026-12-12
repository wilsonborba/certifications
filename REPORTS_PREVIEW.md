# Authorized Reports preview

Original owner record: Hippocampus `19d7a299b5314c66af9a82c7ef03c008`; Certifications #67.

The authoring visual picker opens the selected dataset in the official Reports application at `https://reports.asodya.com/v1/menu/{project}/{report}/{dataset}` with current `lang`, `theme` and `f.*` filters. Reports performs its ordinary authentication and authorization. No session, token, service credential, raw HTML or dataset rows are placed in the link.

For a public readable report and public dataset, **Check compact preview** requests the existing public showcase embed descriptor through the ordinary bounded transport. Both returned source/embed URLs must have the exact official HTTPS host, dataset scope and query; malformed, external, credential-bearing and changed-scope descriptors are rejected. Descriptor HTML is ignored. A second explicit **Open compact preview** action launches the validated official URL, preserving browser user activation. Private datasets only offer the authenticated dataset action.

Changing selection, filters or closing the picker invalidates pending checks. Preview errors do not mutate the source or the saved image. Existing native template rendering, table snapshots, authorized render jobs and immutable learner PNGs remain the save path. The live preview notice explains this distinction.

Validation: analyzer clean; 23 focused VM checks pass, including valid/malformed public descriptors, private rejection before HTTP, ordinary GET headers, two-step public opening, private source opening, and unchanged prepare/attach counters. Six focused Chrome checks passed before the final late-response regression; the seven-case final Chrome gate is recorded separately. Genuine live source opening remains a production acceptance step. Read-only public discovery found the existing Cortex model-usage sample. Its tokens-by-provider public embed descriptor returned HTTP200 with the exact official URLs and 800x480 dimensions. Initial anonymous Certifications showcase probes returned HTTP403. No Reports data was published for testing.
