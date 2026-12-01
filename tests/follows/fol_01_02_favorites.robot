*** Settings ***
Documentation    T-FOL-01 ``PUT /me/following/playlists/{id}`` · Covers: FOL-01, FOL-07, G-01, G-01b, G-10, DB-01 to DB-03
...              T-FOL-02 ``DELETE /me/following/playlists/{id}`` · Covers: FOL-01, G-01, G-11, D-12
...              Auth: ✓. A favorite is a playlist follow; the cases run as fresh users with their own
...              playlists, so the 5-favorite limit and visibility changes don't touch shared data.

Resource         runlist.resource

Name             T-FOL-01 T-FOL-02 Favorite a playlist


*** Test Cases ***
T-FOL-01-H1 Favorite your own private playlist
    Given a fresh user
    And a fresh playlist of the fresh user
    When the fresh user sends PUT /me/following/playlists/${PL_FRESH}
    Then the API answers 200
    And the body matches the favorite-state schema
    And the value of playlist_id is ${PL_FRESH}
    And the value of is_favorite is true
    And the value of visibility is public
    And the value of follower_count is 1
    And the value of my_favorite_count is 1
    When anon sends GET /playlists/${PL_FRESH}
    Then the API answers 200

T-FOL-01-H2 Favoriting is idempotent
    Given a fresh user
    And a fresh playlist of the fresh user
    And the fresh user favorites the playlist ${PL_FRESH}
    When the fresh user sends PUT /me/following/playlists/${PL_FRESH}
    Then the API answers 200
    And the value of follower_count is 1
    And the value of my_favorite_count is 1

T-FOL-01-H3 Favorite someone else's public playlist
    Given a fresh user
    When the fresh user sends PUT /me/following/playlists/${PL_PUBLIC}
    Then the API answers 200
    And the value of is_favorite is true
    When the fresh user sends DELETE /me/following/playlists/${PL_PUBLIC}
    Then the API answers 200

T-FOL-01-H4 Replace a favorite at the limit
    [Tags]    p3
    Given a fresh user at the favorite limit
    When the fresh user sends PUT /me/following/playlists/${FULL.spare}    json={"replaces": ${FULL.favorites}[0]}
    Then the API answers 200
    And the value of playlist_id is ${FULL.spare}
    And the value of is_favorite is true
    And the value of my_favorite_count is 5
    And the value of replaced.playlist_id is ${FULL.favorites}[0]
    And the value of replaced.visibility is private
    And the value of replaced.follower_count is 0

T-FOL-01-L1 A sixth favorite
    [Tags]    p3
    Given a fresh user at the favorite limit
    When the fresh user sends PUT /me/following/playlists/${FULL.spare}
    Then the API answers 422 favorite_limit_reached
    When the fresh user sends GET /playlists/${FULL.spare}
    Then the value of visibility is private

T-FOL-01-N2 Someone else's private playlist
    Given a fresh user
    When the fresh user sends PUT /me/following/playlists/${PL_PRIVATE}
    Then the API answers 404

T-FOL-01-N1 An unknown playlist
    Given a fresh user
    When the fresh user sends PUT /me/following/playlists/${MISSING_ID}
    Then the API answers 404 not_found

T-FOL-01-N1b replaces isn't a favorite
    Given a fresh user
    And a fresh playlist of the fresh user
    When the fresh user sends PUT /me/following/playlists/${PL_FRESH}    json={"replaces": ${PL_PRIVATE}}
    Then the API answers 404
    When the fresh user sends GET /playlists/${PL_FRESH}
    Then the value of visibility is private

T-FOL-01-I1 Values of the wrong type
    Given a fresh user
    And a fresh playlist of the fresh user
    When the fresh user sends PUT /me/following/playlists/abc
    Then the API answers 400 bad_request
    When the fresh user sends PUT /me/following/playlists/${PL_FRESH}    json={"replaces": "x"}
    Then the API answers 400 bad_request

T-FOL-01-I2 replaces isn't positive
    Given a fresh user
    And a fresh playlist of the fresh user
    When the fresh user sends PUT /me/following/playlists/${PL_FRESH}    json={"replaces": 0}
    Then the API answers 422

T-FOL-01-E1 Empty object is the same as no body
    Given a fresh user
    And a fresh playlist of the fresh user
    When the fresh user sends PUT /me/following/playlists/${PL_FRESH}    json={}
    Then the API answers 200
    And the value of is_favorite is true

T-FOL-01-U1 No token
    When anon sends PUT /me/following/playlists/${PL_PUBLIC}
    Then the API answers 401 unauthorized

T-FOL-02-H1 The last favorite makes it private
    Given a fresh user
    And a fresh public playlist of the fresh user
    When the fresh user sends DELETE /me/following/playlists/${PL_FRESH}
    Then the API answers 200
    And the body matches the favorite-state schema
    And the value of is_favorite is false
    And the value of visibility is private
    And the value of follower_count is 0
    When anon sends GET /playlists/${PL_FRESH}
    Then the API answers 404

T-FOL-02-H2 It stays public while others keep it
    Given a fresh user
    And a fresh user known as fresh2
    And a fresh public playlist of the fresh user
    And fresh2 favorites the playlist ${PL_FRESH}
    When the fresh user sends DELETE /me/following/playlists/${PL_FRESH}
    Then the API answers 200
    And the value of visibility is public
    And the value of follower_count is 1
    When anon sends GET /users/${FRESH2}/favorites
    Then the list items[].playlist_id contains ${PL_FRESH}

T-FOL-02-H3 The last non-owner favorite goes
    [Documentation]    Repeats H2's steps first: tests never depend on each other's order.
    Given a fresh user
    And a fresh user known as fresh2
    And a fresh public playlist of the fresh user
    And fresh2 favorites the playlist ${PL_FRESH}
    And the fresh user unfavorites the playlist ${PL_FRESH}
    When fresh2 sends DELETE /me/following/playlists/${PL_FRESH}
    Then the API answers 200
    And the value of visibility is private
    When fresh2 sends GET /playlists/${PL_FRESH}
    Then the API answers 404

T-FOL-02-H4 Unfavoriting is idempotent
    Given a fresh user
    And a fresh playlist of the fresh user
    When the fresh user sends DELETE /me/following/playlists/${PL_FRESH}
    Then the API answers 200
    And the value of is_favorite is false

T-FOL-02-N1 An unknown playlist
    [Documentation]    Q-T-02, closed: ``404`` for a playlist the caller can't view and never had as a favorite.
    Given a fresh user
    When the fresh user sends DELETE /me/following/playlists/${MISSING_ID}
    Then the API answers 404

T-FOL-02-I1 An ID of the wrong type
    Given a fresh user
    When the fresh user sends DELETE /me/following/playlists/abc
    Then the API answers 400 bad_request

T-FOL-02-U1 No token
    When anon sends DELETE /me/following/playlists/${PL_PUBLIC}
    Then the API answers 401 unauthorized
