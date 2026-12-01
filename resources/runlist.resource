*** Settings ***
Documentation    The one resource every suite imports: the Runlist library (Given/When/Then steps),
...              PabotLib (once-only setup, locks), and the run's lifecycle.
...
...              Gherkin: Robot strips the Given/When/Then/And/But prefixes, so
...              ``When the owner sends GET /me`` calls the step ``${who} sends ${method} ${path}``.
...              Step reference: ``make keywords`` (reports/keywords/RunlistLibrary.html), docs/WRITING-TESTS.md.

Library          runlist.RunlistLibrary
Library          pabot.PabotLib


*** Variables ***
${RUN_DATA_KEY}    runlist-run-data


*** Keywords ***
Start The Run
    [Documentation]    Suite setup of ``tests/``: one process creates the run's data (§4.5) and
    ...    shares it as JSON; every process restores it and publishes it as global variables.
    Check The Dev Stack Answers
    Run Setup Only Once    Create And Share The Run Data
    ${state}    Get Parallel Value For Key    ${RUN_DATA_KEY}
    Use Run Data    ${state}

Create And Share The Run Data
    ${state}    Create Run Data
    Set Parallel Value For Key    ${RUN_DATA_KEY}    ${state}

Finish The Run
    [Documentation]    Suite teardown of ``tests/``: the last process deletes every user of the run.
    Run Teardown Only Once    Delete Run Data
