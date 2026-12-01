*** Settings ***
Documentation    T-USR-01 ``GET /users/{username}`` · T-USR-02 ``…/playlists`` · T-USR-03 ``…/favorites``
...              · T-USR-04 ``…/followers`` · T-USR-05 ``…/following``. Auth: – · Covers: USR-01 to USR-05, G-02
...
...              Run data: editor, then stranger, follow owner; owner favorites ``pl_public``.
...              Other tests may add followers to owner at the same time, so orders are checked as
...              relative orders, never as absolute positions.

Resource         runlist.resource

Name             T-USR Public profiles and social lists


*** Test Cases ***
T-USR-01-H1 A public profile
    When anon sends GET /users/${OWNER}
    Then the API answers 200
    And the body matches the user-profile schema
    And the value of username is ${OWNER}
    And the body has no email
    And the body has no is_followed_by_me

T-USR-01-H2 is_followed_by_me with a token
    When the stranger sends GET /users/${OWNER}
    Then the API answers 200
    And the value of is_followed_by_me is true
    When the viewer sends GET /users/${OWNER}
    Then the value of is_followed_by_me is false

T-USR-01-N1 An unknown user
    When anon sends GET /users/${MISSING}
    Then the API answers 404 not_found

T-USR-01-I1 A username that can't exist
    When anon sends GET /users/BAD%20NAME
    Then the API answers 404 not_found

T-USR-02-H1 Public playlists only
    When anon sends GET /users/${OWNER}/playlists?limit=100
    Then the API answers 200
    And the body matches the playlist-summary-page schema
    And the list items[].playlist_id contains ${PL_PUBLIC}
    And the list items[].playlist_id does not contain ${PL_PRIVATE}
    And the list items[].playlist_id does not contain ${PL_SHARED}
    And every item has visibility equal to public

T-USR-02-H2 Even for the owner
    When the owner sends GET /users/${OWNER}/playlists?limit=100
    Then the API answers 200
    And the list items[].playlist_id contains ${PL_PUBLIC}
    And the list items[].playlist_id does not contain ${PL_PRIVATE}
    And the list items[].playlist_id does not contain ${PL_SHARED}

T-USR-02-N1 An unknown user
    When anon sends GET /users/${MISSING}/playlists
    Then the API answers 404 not_found

T-USR-02-I1 Paging out of range
    When anon sends GET /users/${OWNER}/playlists?limit=0
    Then the API answers 422

T-USR-02-E1 No public playlists
    Given a fresh user
    When anon sends GET /users/${FRESH}/playlists
    Then the API answers 200
    And the page is empty

T-USR-03-H1 A user's favorites
    When anon sends GET /users/${OWNER}/favorites
    Then the API answers 200
    And the body matches the favorite-list schema
    And the item with playlist_id ${PL_PUBLIC} has visibility equal to public
    And the item with playlist_id ${PL_PUBLIC} has owner.username equal to ${OWNER}
    And the item with playlist_id ${PL_PUBLIC} has favorited_at set
    And the list items has at most 5 items
    And the body has no limit
    And the body has no offset

T-USR-03-H2 Sort by name
    Given a fresh user who favorited playlists named c, A, b
    When anon sends GET /users/${FRESH}/favorites?sort=name
    Then the API answers 200
    And the list items[].name is A, b, c

T-USR-03-N1 An unknown user
    When anon sends GET /users/${MISSING}/favorites
    Then the API answers 404 not_found

T-USR-03-I1 An unknown sort
    When anon sends GET /users/${OWNER}/favorites?sort=bogus
    Then the API answers 422 invalid_sort

T-USR-03-E1 No favorites
    Given a fresh user
    When anon sends GET /users/${FRESH}/favorites
    Then the API answers 200
    And the page is empty

T-USR-04-H1 Who follows a user, newest first
    When anon sends GET /users/${OWNER}/followers?limit=100
    Then the API answers 200
    And the body matches the user-card-page schema
    And the list items[].username has ${STRANGER} before ${EDITOR}

T-USR-04-N1 An unknown user
    When anon sends GET /users/${MISSING}/followers
    Then the API answers 404 not_found

T-USR-04-I1 Paging out of range
    When anon sends GET /users/${OWNER}/followers?limit=101
    Then the API answers 422

T-USR-04-E1 No followers
    Given a fresh user
    When anon sends GET /users/${FRESH}/followers
    Then the API answers 200
    And the page is empty

T-USR-05-H1 Whom a user follows
    When anon sends GET /users/${STRANGER}/following
    Then the API answers 200
    And the body matches the user-card-page schema
    And the list items[].username contains ${OWNER}

T-USR-05-N1 An unknown user
    When anon sends GET /users/${MISSING}/following
    Then the API answers 404 not_found

T-USR-05-I1 Paging out of range
    When anon sends GET /users/${STRANGER}/following?offset=-1
    Then the API answers 422

T-USR-05-E1 Follows nobody
    Given a fresh user
    When anon sends GET /users/${FRESH}/following
    Then the API answers 200
    And the page is empty
