*** Settings ***
Documentation    ``GET /me/playlists`` · Auth: ✓ · Covers: ACC-18, G-07 to G-09

Resource         runlist.resource

Name             T-ACC-06 My playlists


*** Test Cases ***
T-ACC-06-H1 Owned and shared playlists
    When the owner sends GET /me/playlists?limit=100
    Then the API answers 200
    And the body matches the my-playlist-page schema
    And the page echoes limit 100 and offset 0
    And the list items[].playlist_id contains all of ${PL_PRIVATE}, ${PL_PUBLIC}, ${PL_SHARED}
    And the item with playlist_id ${PL_PRIVATE} has my_role equal to owner
    And the item with playlist_id ${PL_SHARED} has my_role equal to owner
    And the item with playlist_id ${PL_PUBLIC} has track_count equal to 3
    And the item with playlist_id ${PL_SHARED} has visibility equal to private
    And every item has the keys my_role, visibility, track_count, version

T-ACC-06-H2 A collaborator sees the shared playlist
    When the editor sends GET /me/playlists?limit=100
    Then the API answers 200
    And the item with playlist_id ${PL_SHARED} has my_role equal to editor

T-ACC-06-H3 Filter by role
    [Documentation]    The fixture editor owns nothing; it first gets a playlist of its own, so the
    ...    filter is checked on a list that isn't empty.
    Given a fresh playlist of the editor
    When the editor sends GET /me/playlists?role=owner&limit=100
    Then the API answers 200
    And the list items[].playlist_id does not contain ${PL_SHARED}
    And the list items[].playlist_id contains ${PL_FRESH}
    And every item has my_role equal to owner

T-ACC-06-H4 Sort by name, accent- and case-insensitive
    Given a fresh user
    And a fresh playlist of the fresh user    name=Ébano    tracks=none
    And a fresh playlist of the fresh user    name=alpha    tracks=none
    And a fresh playlist of the fresh user    name=Beta    tracks=none
    When the fresh user sends GET /me/playlists?sort=name
    Then the API answers 200
    And the list items[].name is alpha, Beta, Ébano

T-ACC-06-H5 Sort by last added
    Given a fresh user
    ${older}    And a fresh playlist of the fresh user    name=Older    tracks=none
    ${newer}    And a fresh playlist of the fresh user    name=Newer    tracks=none
    And the fresh user adds the tracks ${CATALOG.t1} to the playlist ${older}
    When the fresh user sends GET /me/playlists?sort=last_added
    Then the API answers 200
    And the list items[].playlist_id is ${older}, ${newer}
    And the item with playlist_id ${older} has last_added_at set
    And the item with playlist_id ${newer} has last_added_at equal to null

T-ACC-06-H6 Contains a track
    Given a fresh playlist of the owner    tracks=none
    When the owner sends GET /me/playlists?contains_track=${CATALOG.t1}&limit=100
    Then the API answers 200
    And the item with playlist_id ${PL_PRIVATE} has contains_track equal to true
    And the item with playlist_id ${PL_PUBLIC} has contains_track equal to true
    And the item with playlist_id ${PL_SHARED} has contains_track equal to true
    And the item with playlist_id ${PL_FRESH} has contains_track equal to false

T-ACC-06-H7 Is a favorite
    When the owner sends GET /me/playlists?limit=100
    Then the API answers 200
    And the item with playlist_id ${PL_PUBLIC} has is_favorite equal to true
    And the item with playlist_id ${PL_PRIVATE} has is_favorite equal to false

T-ACC-06-I1 An unknown role
    When the owner sends GET /me/playlists?role=admin
    Then the API answers 422 invalid_role

T-ACC-06-I2 An unknown sort
    When the owner sends GET /me/playlists?sort=random
    Then the API answers 422 invalid_sort

T-ACC-06-I3 contains_track of the wrong type
    When the owner sends GET /me/playlists?contains_track=abc
    Then the API answers 400 bad_request

T-ACC-06-I4 contains_track not positive
    When the owner sends GET /me/playlists?contains_track=0
    Then the API answers 422

T-ACC-06-I5 Paging out of range
    When the owner sends GET /me/playlists?limit=0
    Then the API answers 422
    When the owner sends GET /me/playlists?limit=101
    Then the API answers 422
    When the owner sends GET /me/playlists?offset=-1
    Then the API answers 422

T-ACC-06-E1 No playlists
    Given a fresh user
    When the fresh user sends GET /me/playlists
    Then the API answers 200
    And the page is empty

T-ACC-06-U1 No token
    When anon sends GET /me/playlists
    Then the API answers 401 unauthorized
