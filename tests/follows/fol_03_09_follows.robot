*** Settings ***
Documentation    T-FOL-03/-04 follow and unfollow an artist · T-FOL-05/-06 a user · T-FOL-07 followed
...              artists · T-FOL-08 favorites · T-FOL-09 a playlist's followers. Covers: FOL-02 to FOL-09, G-02
...
...              Cases that change an artist's or the owner's follower count are ``serial``: no two
...              of them run at the same time, so a before/after comparison holds.

Resource         runlist.resource

Name             T-FOL-03 to T-FOL-09 Follow artists and users


*** Test Cases ***
T-FOL-03-H1 Follow an artist
    [Tags]    serial
    Given a fresh user
    When the fresh user sends PUT /me/following/artists/${CATALOG.band2}
    Then the API answers 204
    When the fresh user sends GET /artists/${CATALOG.band2}
    Then the value of is_followed_by_me is true

T-FOL-03-H2 The counter goes up once
    [Tags]    serial    p3
    Given a fresh user
    And anon sends GET /artists/${CATALOG.band2}
    ${before}    Response Value    follower_count
    And the fresh user sends PUT /me/following/artists/${CATALOG.band2}
    And the fresh user sends PUT /me/following/artists/${CATALOG.band2}
    When anon sends GET /artists/${CATALOG.band2}
    Then the value of follower_count is ${before + 1}

T-FOL-03-H3 Following is idempotent
    [Tags]    serial
    Given a fresh user
    And the fresh user follows the artist ${CATALOG.band2}
    When the fresh user sends PUT /me/following/artists/${CATALOG.band2}
    Then the API answers 204

T-FOL-03-N1 An unknown artist
    Given a fresh user
    When the fresh user sends PUT /me/following/artists/${MISSING}
    Then the API answers 404 not_found

T-FOL-03-U1 No token
    When anon sends PUT /me/following/artists/${CATALOG.band2}
    Then the API answers 401 unauthorized

T-FOL-04-H1 Unfollow an artist
    [Tags]    serial
    Given a fresh user
    And the fresh user follows the artist ${CATALOG.band2}
    When the fresh user sends DELETE /me/following/artists/${CATALOG.band2}
    Then the API answers 204
    When the fresh user sends GET /artists/${CATALOG.band2}
    Then the value of is_followed_by_me is false

T-FOL-04-H2 Unfollowing is idempotent
    Given a fresh user
    When the fresh user sends DELETE /me/following/artists/${CATALOG.band2}
    Then the API answers 204

T-FOL-04-N1 An unknown artist
    Given a fresh user
    When the fresh user sends DELETE /me/following/artists/${MISSING}
    Then the API answers 404 not_found

T-FOL-04-U1 No token
    When anon sends DELETE /me/following/artists/${CATALOG.band2}
    Then the API answers 401 unauthorized

T-FOL-05-H1 Follow a user
    [Tags]    serial
    Given a fresh user
    When the fresh user sends PUT /me/following/users/${OWNER}
    Then the API answers 204
    When anon sends GET /users/${OWNER}/followers?limit=100
    Then the list items[].username contains ${FRESH}
    When anon sends GET /users/${FRESH}
    Then the value of following_count is 1

T-FOL-05-H2 Following is idempotent
    [Tags]    serial
    Given a fresh user
    And the fresh user follows the user ${OWNER}
    When the fresh user sends PUT /me/following/users/${OWNER}
    Then the API answers 204
    When anon sends GET /users/${FRESH}
    Then the value of following_count is 1

T-FOL-05-I1 Follow yourself
    Given a fresh user
    When the fresh user sends PUT /me/following/users/${FRESH}
    Then the API answers 422 cannot_follow_self

T-FOL-05-N1 An unknown user
    Given a fresh user
    When the fresh user sends PUT /me/following/users/${MISSING}
    Then the API answers 404 not_found

T-FOL-05-U1 No token
    When anon sends PUT /me/following/users/${OWNER}
    Then the API answers 401 unauthorized

T-FOL-06-H1 Unfollow a user
    [Tags]    serial
    Given a fresh user
    And the fresh user follows the user ${OWNER}
    When the fresh user sends DELETE /me/following/users/${OWNER}
    Then the API answers 204
    When anon sends GET /users/${FRESH}
    Then the value of following_count is 0

T-FOL-06-H2 Unfollowing is idempotent
    Given a fresh user
    When the fresh user sends DELETE /me/following/users/${OWNER}
    Then the API answers 204

T-FOL-06-N1 An unknown user
    Given a fresh user
    When the fresh user sends DELETE /me/following/users/${MISSING}
    Then the API answers 404 not_found

T-FOL-06-U1 No token
    When anon sends DELETE /me/following/users/${OWNER}
    Then the API answers 401 unauthorized

T-FOL-07-H1 Followed artists
    [Tags]    serial
    Given a fresh user
    And the fresh user follows the artist ${CATALOG.band}
    And the fresh user follows the artist ${CATALOG.band2}
    When the fresh user sends GET /me/following/artists
    Then the API answers 200
    And the body matches the followed-artist-page schema
    And the list items[].artist.slug contains all of ${CATALOG.band}, ${CATALOG.band2}

T-FOL-07-I1 Paging out of range
    Given a fresh user
    When the fresh user sends GET /me/following/artists?limit=0
    Then the API answers 422

T-FOL-07-E1 None followed
    Given a fresh user
    When the fresh user sends GET /me/following/artists
    Then the API answers 200
    And the page is empty

T-FOL-07-U1 No token
    When anon sends GET /me/following/artists
    Then the API answers 401 unauthorized

T-FOL-08-H1 Favorites, oldest first by default
    [Tags]    known-issue    F-08
    Given a fresh user who favorited playlists named c, A, b
    When the fresh user sends GET /me/following/playlists
    Then the API answers 200
    And the body matches the followed-playlist-page schema
    And the list items[].playlist.name is c, A, b

T-FOL-08-H2 Sort by name
    Given a fresh user who favorited playlists named c, A, b
    When the fresh user sends GET /me/following/playlists?sort=name
    Then the API answers 200
    And the list items[].playlist.name is A, b, c

T-FOL-08-I1 An unknown sort
    Given a fresh user
    When the fresh user sends GET /me/following/playlists?sort=bogus
    Then the API answers 422 invalid_sort

T-FOL-08-E1 No favorites
    Given a fresh user
    When the fresh user sends GET /me/following/playlists
    Then the API answers 200
    And the page is empty

T-FOL-08-U1 No token
    When anon sends GET /me/following/playlists
    Then the API answers 401 unauthorized

T-FOL-09-H1 Followers of a public playlist
    When anon sends GET /playlists/${PL_PUBLIC}/followers
    Then the API answers 200
    And the body matches the user-card-page schema
    And the list items[].username contains ${OWNER}

T-FOL-09-N2 A private playlist
    When anon sends GET /playlists/${PL_PRIVATE}/followers
    Then the API answers 404
    When the stranger sends GET /playlists/${PL_PRIVATE}/followers
    Then the API answers 404

T-FOL-09-N1 An unknown playlist
    When anon sends GET /playlists/${MISSING_ID}/followers
    Then the API answers 404

T-FOL-09-I1 An ID of the wrong type
    When anon sends GET /playlists/abc/followers
    Then the API answers 400 bad_request

T-FOL-09-I2 Paging out of range
    When anon sends GET /playlists/${PL_PUBLIC}/followers?limit=101
    Then the API answers 422

T-FOL-09-E1 No followers
    When the owner sends GET /playlists/${PL_PRIVATE}/followers
    Then the API answers 200
    And the page is empty
