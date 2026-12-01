*** Settings ***
Documentation    ``GET /playlists/random`` · Auth: – / ✓ · Covers: G-06

Resource         runlist.resource

Name             T-PL-05 Random public playlists


*** Test Cases ***
T-PL-05-H1 Random public playlists, anon
    When anon sends GET /playlists/random?limit=5
    Then the API answers 200
    And the body matches the playlist-sample schema
    And the list items has at most 5 items
    And the body has no total

T-PL-05-H2 Excludes the caller's own playlists and favorites
    When the owner sends GET /playlists/random?limit=100
    Then the API answers 200
    And the list items[].playlist_id does not contain ${PL_PUBLIC}

T-PL-05-H3 Other users' public playlists
    [Documentation]    dev has few public playlists, so a limit of 100 returns them all.
    When the stranger sends GET /playlists/random?limit=100
    Then the API answers 200
    And the list items[].playlist_id contains ${PL_PUBLIC}
    And every item has visibility equal to public

T-PL-05-H4 exclude
    When the stranger sends GET /playlists/random?limit=100&exclude=${PL_PUBLIC}
    Then the API answers 200
    And the list items[].playlist_id does not contain ${PL_PUBLIC}

T-PL-05-H5 The default limit
    When anon sends GET /playlists/random
    Then the API answers 200
    And the list items has at most 12 items

T-PL-05-I1 A limit out of range
    When anon sends GET /playlists/random?limit=0
    Then the API answers 422
    When anon sends GET /playlists/random?limit=101
    Then the API answers 422

T-PL-05-I2 Values of the wrong type
    When anon sends GET /playlists/random?limit=abc
    Then the API answers 400 bad_request
    When anon sends GET /playlists/random?exclude=abc
    Then the API answers 400 bad_request

T-PL-05 An empty exclude is ignored
    [Documentation]    The design's unnumbered row ``E``: ``?exclude=`` answers ``200``.
    [Tags]    empty    p2
    When anon sends GET /playlists/random?exclude=
    Then the API answers 200
