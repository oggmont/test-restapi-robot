*** Settings ***
Documentation    ``GET /search?q=`` · Auth: – · Covers: SRC-01 to SRC-05

Resource         runlist.resource

Name             T-SRC-01 Search everything


*** Test Cases ***
T-SRC-01-H1 Search everything
    When anon sends GET /search?q=come together
    Then the API answers 200
    And the body matches the search-results schema
    And the value of query is come together
    And every item has the keys kind, id, name, context, score
    And the list items[?kind=='song'].name contains Come Together
    And the list items[?kind=='track'].name contains Come Together

T-SRC-01-H2 Filter by kind
    When anon sends GET /search?q=come together&types=song
    Then the API answers 200
    And every item has kind equal to song

T-SRC-01-H3 Accent-insensitive
    When anon sends GET /search?q=jose
    Then the API answers 200
    And the list items[?kind=='artist'].name contains José José

T-SRC-01-H4 Artists carry their slug
    When anon sends GET /search?q=beatles&types=artist
    Then the API answers 200
    And the item with name The Beatles has slug equal to ${CATALOG.band}

T-SRC-01-H5 Public playlists only
    When anon sends GET /search?q=${RUN}&types=playlist
    Then the API answers 200
    And the list items[].name contains ${PL_PUBLIC.name}
    And the list items[].name does not contain ${PL_PRIVATE.name}
    And the list items[].name does not contain ${PL_SHARED.name}

T-SRC-01-H6 Limit
    When anon sends GET /search?q=the&limit=3
    Then the API answers 200
    And the list items has at most 3 items

T-SRC-01-I1 An unknown kind
    When anon sends GET /search?q=beatles&types=bogus
    Then the API answers 422 invalid_type

T-SRC-01-I2 Too long
    When anon sends GET /search?q=${{'x' * 101}}
    Then the API answers 422

T-SRC-01-I3 A limit out of range
    When anon sends GET /search?q=beatles&limit=0
    Then the API answers 422
    When anon sends GET /search?q=beatles&limit=101
    Then the API answers 422

T-SRC-01-E1 Blank
    When anon sends GET /search?q=
    Then the API answers 422
    When anon sends GET /search?q=%20
    Then the API answers 422

T-SRC-01-E2 Missing
    When anon sends GET /search
    Then the API answers 400 bad_request
