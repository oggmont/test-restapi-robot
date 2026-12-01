*** Settings ***
Documentation    Liked tracks (T-LIB-01 to -04) and saved albums (T-LIB-05 to -07). Auth: ✓
...              · Covers: LIB-01 to LIB-06, GEN-11, GEN-12. Every case runs as a fresh user, so
...              the lists start empty.

Resource         runlist.resource

Name             T-LIB Library


*** Test Cases ***
T-LIB-01-H1 Liked tracks, newest first
    Given a fresh user
    And the fresh user likes the track ${CATALOG.t1}
    And the fresh user likes the track ${CATALOG.t2}
    When the fresh user sends GET /me/tracks
    Then the API answers 200
    And the body matches the saved-track-page schema
    And the list items[].track.track_id is ${CATALOG.t2}, ${CATALOG.t1}
    And every item has the keys saved_at, track

T-LIB-01-H2 Keyset cursor
    Given a fresh user
    And the fresh user likes the track ${CATALOG.t1}
    And the fresh user likes the track ${CATALOG.t2}
    And the fresh user sends GET /me/tracks
    ${saved_at}    Response Value    items[0].saved_at
    When the fresh user sends GET /me/tracks?before=${saved_at}&before_id=${CATALOG.t2}
    Then the API answers 200
    And the list items[].track.track_id is ${CATALOG.t1}

T-LIB-01-I1 A bad cursor
    Given a fresh user
    When the fresh user sends GET /me/tracks?before=yesterday
    Then the API answers 400 bad_request

T-LIB-01-I2 Paging out of range
    Given a fresh user
    When the fresh user sends GET /me/tracks?limit=0
    Then the API answers 422

T-LIB-01-E1 Nothing liked
    Given a fresh user
    When the fresh user sends GET /me/tracks
    Then the API answers 200
    And the page is empty

T-LIB-01-U1 No token
    When anon sends GET /me/tracks
    Then the API answers 401 unauthorized

T-LIB-02-H1 Like a track
    Given a fresh user
    When the fresh user sends PUT /me/tracks/${CATALOG.t1}
    Then the API answers 204
    When the fresh user sends GET /me/tracks/contains?ids=${CATALOG.t1}
    Then the value of "${CATALOG.t1}" is true

T-LIB-02-H2 Liking is idempotent
    Given a fresh user
    And the fresh user sends PUT /me/tracks/${CATALOG.t1}
    When the fresh user sends PUT /me/tracks/${CATALOG.t1}
    Then the API answers 204
    When the fresh user sends GET /me/tracks
    Then the list items[].track.track_id is ${CATALOG.t1}

T-LIB-02-N1 An unknown track
    Given a fresh user
    When the fresh user sends PUT /me/tracks/${MISSING_ID}
    Then the API answers 404 not_found

T-LIB-02-I1 An ID of the wrong type
    Given a fresh user
    When the fresh user sends PUT /me/tracks/abc
    Then the API answers 400 bad_request

T-LIB-02-U1 No token
    When anon sends PUT /me/tracks/${CATALOG.t1}
    Then the API answers 401 unauthorized

T-LIB-03-H1 Unlike a track
    Given a fresh user
    And the fresh user likes the track ${CATALOG.t1}
    When the fresh user sends DELETE /me/tracks/${CATALOG.t1}
    Then the API answers 204
    When the fresh user sends GET /me/tracks/contains?ids=${CATALOG.t1}
    Then the value of "${CATALOG.t1}" is false

T-LIB-03-H2 Unliking is idempotent
    Given a fresh user
    When the fresh user sends DELETE /me/tracks/${CATALOG.t1}
    Then the API answers 204

T-LIB-03-N1 An unknown track
    Given a fresh user
    When the fresh user sends DELETE /me/tracks/${MISSING_ID}
    Then the API answers 404 not_found

T-LIB-03-I1 An ID of the wrong type
    Given a fresh user
    When the fresh user sends DELETE /me/tracks/abc
    Then the API answers 400 bad_request

T-LIB-03-U1 No token
    When anon sends DELETE /me/tracks/${CATALOG.t1}
    Then the API answers 401 unauthorized

T-LIB-04-H1 Liked or not, per ID
    Given a fresh user
    And the fresh user likes the track ${CATALOG.t1}
    When the fresh user sends GET /me/tracks/contains?ids=${CATALOG.t1},${CATALOG.t2},${CATALOG.t3}
    Then the API answers 200
    And the body matches the contains-map schema
    And the value of "${CATALOG.t1}" is true
    And the value of "${CATALOG.t2}" is false
    And the value of "${CATALOG.t3}" is false

T-LIB-04-H2 Unknown IDs answer false
    Given a fresh user
    When the fresh user sends GET /me/tracks/contains?ids=${MISSING_ID}
    Then the API answers 200
    And the value of "${MISSING_ID}" is false

T-LIB-04-I1 An ID of the wrong type
    Given a fresh user
    When the fresh user sends GET /me/tracks/contains?ids=abc
    Then the API answers 400 bad_request

T-LIB-04-I2 An ID that isn't positive
    Given a fresh user
    When the fresh user sends GET /me/tracks/contains?ids=0
    Then the API answers 422

T-LIB-04-I3 Too many IDs
    Given a fresh user
    When the fresh user sends GET /me/tracks/contains?ids=${{','.join(str(i) for i in range(1, 102))}}
    Then the API answers 422

T-LIB-04-E1 Empty or missing ids
    Given a fresh user
    When the fresh user sends GET /me/tracks/contains?ids=
    Then the API answers 422
    When the fresh user sends GET /me/tracks/contains
    Then the API answers 400

T-LIB-04-U1 No token
    When anon sends GET /me/tracks/contains?ids=${CATALOG.t1}
    Then the API answers 401 unauthorized

T-LIB-05-H1 Saved albums
    Given a fresh user
    And the fresh user saves the album ${CATALOG.album_id}
    When the fresh user sends GET /me/albums
    Then the API answers 200
    And the body matches the saved-album-page schema
    And the item with album.album_id ${CATALOG.album_id} has album.title equal to Abbey Road
    And the item with album.album_id ${CATALOG.album_id} has saved_at set

T-LIB-05-I1 Paging out of range
    Given a fresh user
    When the fresh user sends GET /me/albums?limit=101
    Then the API answers 422

T-LIB-05-E1 Nothing saved
    Given a fresh user
    When the fresh user sends GET /me/albums
    Then the API answers 200
    And the page is empty

T-LIB-05-U1 No token
    When anon sends GET /me/albums
    Then the API answers 401 unauthorized

T-LIB-06-H1 Save an album
    Given a fresh user
    When the fresh user sends PUT /me/albums/${CATALOG.album_id}
    Then the API answers 204
    When the fresh user sends GET /albums/${CATALOG.album_id}
    Then the value of is_saved_by_me is true

T-LIB-06-H2 Saving is idempotent
    Given a fresh user
    And the fresh user saves the album ${CATALOG.album_id}
    When the fresh user sends PUT /me/albums/${CATALOG.album_id}
    Then the API answers 204

T-LIB-06-N1 An unknown album
    Given a fresh user
    When the fresh user sends PUT /me/albums/${MISSING_ID}
    Then the API answers 404 not_found

T-LIB-06-I1 An ID of the wrong type
    Given a fresh user
    When the fresh user sends PUT /me/albums/abc
    Then the API answers 400 bad_request

T-LIB-06-U1 No token
    When anon sends PUT /me/albums/${CATALOG.album_id}
    Then the API answers 401 unauthorized

T-LIB-07-H1 Remove a saved album
    Given a fresh user
    And the fresh user saves the album ${CATALOG.album_id}
    When the fresh user sends DELETE /me/albums/${CATALOG.album_id}
    Then the API answers 204
    When the fresh user sends GET /albums/${CATALOG.album_id}
    Then the value of is_saved_by_me is false

T-LIB-07-H2 Removing is idempotent
    Given a fresh user
    When the fresh user sends DELETE /me/albums/${CATALOG.album_id}
    Then the API answers 204

T-LIB-07-N1 An unknown album
    Given a fresh user
    When the fresh user sends DELETE /me/albums/${MISSING_ID}
    Then the API answers 404 not_found

T-LIB-07-I1 An ID of the wrong type
    Given a fresh user
    When the fresh user sends DELETE /me/albums/abc
    Then the API answers 400 bad_request

T-LIB-07-U1 No token
    When anon sends DELETE /me/albums/${CATALOG.album_id}
    Then the API answers 401 unauthorized
