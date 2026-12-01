*** Settings ***
Documentation     Runlist REST API tests, built from design-system-runlist/API-Test-Design.md.
...
...               Dev only: the library refuses any ``BASE_URL`` that isn't the local dev stack.
...               The run signs up its own users and creates its own playlists (§4.5), and deletes
...               them at the end; each test deletes what it created itself.

Resource          runlist.resource

Suite Setup       Start The Run
Suite Teardown    Finish The Run
