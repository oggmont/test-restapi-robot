*** Settings ***
Documentation    ``GET /me/feed`` · Auth: ✓ · Covers: ACC-19

Resource         runlist.resource

Name             T-ACC-07 Feed


*** Test Cases ***
T-ACC-07-H1 Entries of a playlist the caller collaborates on
    Given a fresh shared playlist
    And the editor adds the tracks ${CATALOG.t4} to the playlist ${PL_FRESH}
    When the viewer sends GET /me/feed
    Then the API answers 200
    And the body matches the feed-page schema
    And the value of items[0].track.track_id is ${CATALOG.t4}
    And the value of items[0].playlist.playlist_id is ${PL_FRESH}
    And the values of items[].added_at are in descending order

T-ACC-07-H2 Entries of a followed playlist
    Given a fresh user
    And the fresh user favorites the playlist ${PL_PUBLIC}
    When the fresh user sends GET /me/feed
    Then the API answers 200
    And every item has playlist.playlist_id equal to ${PL_PUBLIC}
    And the list items[].track.track_id contains all of ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}

T-ACC-07-I1 Paging out of range
    Given a fresh user
    When the fresh user sends GET /me/feed?limit=101
    Then the API answers 422

T-ACC-07-E1 An empty feed
    Given a fresh user
    When the fresh user sends GET /me/feed
    Then the API answers 200
    And the page is empty

T-ACC-07-U1 No token
    When anon sends GET /me/feed
    Then the API answers 401 unauthorized
