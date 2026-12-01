*** Settings ***
Documentation    ``GET /reference/{name}`` · Auth: – · Covers: REF-01 to REF-03

Resource         runlist.resource

Name             T-REF-01 Reference data


*** Variables ***
@{LISTS}
...         countries
...         artist-types
...         album-types
...         artist-roles
...         credit-roles
...         playlist-visibilities
...         playlist-roles


*** Test Cases ***
T-REF-01-H1 Every list
    [Documentation]    Data-driven over the seven lists; a templated test reports every failing list.
    [Template]    The reference list ${name} answers allowed values
    FOR    ${name}    IN    @{LISTS}
        ${name}
    END

T-REF-01-H2 Known values
    When anon sends GET /reference/playlist-visibilities
    Then the list [].code contains all of public, unlisted, private
    When anon sends GET /reference/playlist-roles
    Then the list [].code contains all of editor, viewer

T-REF-01-N1 An unknown list
    When anon sends GET /reference/${MISSING}
    Then the API answers 404 not_found

T-REF-01-I1 The wrong case
    When anon sends GET /reference/COUNTRIES
    Then the API answers 404


*** Keywords ***
The reference list ${name} answers allowed values
    When anon sends GET /reference/${name}
    Then the API answers 200
    And the body matches the reference-list schema
    And the list @ is not empty
    And the header Cache-Control matches max-age=\\d+
