*** Settings ***
Documentation    T-ADM-04 ``POST /admin/albums/{id}/tracks`` · T-ADM-05 ``PUT /admin/albums/{id}/genres``
...              · T-ADM-06 ``POST /admin/songs/{id}/credits``. Auth: curator · Covers: ADM-07 to ADM-09, ADM-12, ADM-13
...
...              Each case works on an album of its own (``${ALBUM}``). Q-T-07: a new track gets no
...              song, so there is no song the tests own; T-ADM-06's happy path and duplicate would
...              change seed data and are skipped. Its refusals change nothing and run on a seed song.

Resource         runlist.resource

Test Setup       Given the admin is signed in

Test Tags        admin

Name             T-ADM-04 to T-ADM-06 Catalog administration: tracks, genres, credits


*** Test Cases ***
T-ADM-04-H1 Add tracks
    Given an album created by the admin
    When the admin sends POST /admin/albums/${ALBUM}/tracks
    ...    json={"tracks": [{"name": "Track ${RUN}", "track_number": 1, "milliseconds": 180000}]}
    Then the API answers 201
    And the list items[].name contains Track ${RUN}
    When anon sends GET /albums/${ALBUM}/tracks
    Then the list items[].name contains Track ${RUN}

T-ADM-04-C1 The track number is taken
    Given an album created by the admin
    And the admin sends POST /admin/albums/${ALBUM}/tracks
    ...    json={"tracks": [{"name": "First ${RUN}", "disc_number": 1, "track_number": 1, "milliseconds": 180000}]}
    When the admin sends POST /admin/albums/${ALBUM}/tracks
    ...    json={"tracks": [{"name": "Again ${RUN}", "disc_number": 1, "track_number": 1, "milliseconds": 180000}]}
    Then the API answers one of 409, 422

T-ADM-04-I1 Bad values
    Given an album created by the admin
    When the admin sends POST /admin/albums/${ALBUM}/tracks
    ...    json={"tracks": [{"name": "Zero ${RUN}", "track_number": 2, "milliseconds": 0}]}
    Then the API answers 422
    And the error names the field tracks
    When the admin sends POST /admin/albums/${ALBUM}/tracks
    ...    json={"tracks": [{"name": "ISRC ${RUN}", "track_number": 3, "milliseconds": 1000, "isrc": "bad"}]}
    Then the API answers 422
    And the error names the field tracks

T-ADM-04-N1 An unknown album
    When the admin sends POST /admin/albums/${MISSING_ID}/tracks
    ...    json={"tracks": [{"name": "x", "track_number": 1, "milliseconds": 1000}]}
    Then the API answers 404

T-ADM-04-E1 An empty list
    Given an album created by the admin
    When the admin sends POST /admin/albums/${ALBUM}/tracks    json={"tracks": []}
    Then the API answers 422

T-ADM-04-E2 No body
    Given an album created by the admin
    When the admin sends POST /admin/albums/${ALBUM}/tracks
    Then the API answers 400 bad_request

T-ADM-04-F1 A listener
    When the stranger sends POST /admin/albums/${CATALOG.album_id}/tracks
    ...    json={"tracks": [{"name": "x", "track_number": 99, "milliseconds": 1000}]}
    Then the API answers 403 forbidden

T-ADM-04-U1 No token
    When anon sends POST /admin/albums/1/tracks
    ...    json={"tracks": [{"name": "x", "track_number": 99, "milliseconds": 1000}]}
    Then the API answers 401 unauthorized

T-ADM-05-H1 Replace the genres
    Given an album created by the admin
    When the admin sends PUT /admin/albums/${ALBUM}/genres
    ...    json={"genres": [{"genre_id": ${CATALOG.other_genre_id}, "is_primary": true}]}
    Then the API answers 200
    When anon sends GET /albums/${ALBUM}
    Then the API answers 200
    And the list genres has 1 items

T-ADM-05-I1 Not exactly one primary genre
    Given an album created by the admin
    When the admin sends PUT /admin/albums/${ALBUM}/genres
    ...    json={"genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": false}]}
    Then the API answers 422
    When the admin sends PUT /admin/albums/${ALBUM}/genres
    ...    json={"genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}, {"genre_id": ${CATALOG.other_genre_id}, "is_primary": true}]}
    Then the API answers 422

T-ADM-05-I2 An unknown genre
    Given an album created by the admin
    When the admin sends PUT /admin/albums/${ALBUM}/genres
    ...    json={"genres": [{"genre_id": ${MISSING_ID}, "is_primary": true}]}
    Then the API answers 422

T-ADM-05-N1 An unknown album
    When the admin sends PUT /admin/albums/${MISSING_ID}/genres
    ...    json={"genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}]}
    Then the API answers 404

T-ADM-05-E1 Empty object
    Given an album created by the admin
    When the admin sends PUT /admin/albums/${ALBUM}/genres    json={}
    Then the API answers 422
    And the error names the field genres

T-ADM-05-F1 A listener
    When the stranger sends PUT /admin/albums/${CATALOG.album_id}/genres
    ...    json={"genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}]}
    Then the API answers 403 forbidden

T-ADM-05-U1 No token
    When anon sends PUT /admin/albums/1/genres    json={"genres": [{"genre_id": 1, "is_primary": true}]}
    Then the API answers 401 unauthorized

T-ADM-06-H1 Add a credit
    [Tags]    not-reachable
    Skip    Q-T-07: a new track gets no song, so there is no song the tests own (the case would change seed data)

T-ADM-06-C1 A duplicate credit
    [Tags]    not-reachable
    Skip    Q-T-07: a new track gets no song, so there is no song the tests own (the case would change seed data)

T-ADM-06-I1 An unknown person or role
    When the admin sends POST /admin/songs/${CATALOG.song_id}/credits
    ...    json={"credits": [{"person_id": ${MISSING_ID}, "role": "writer"}]}
    Then the API answers 422
    When the admin sends POST /admin/songs/${CATALOG.song_id}/credits
    ...    json={"credits": [{"person_id": ${CATALOG.person_id}, "role": "bogus"}]}
    Then the API answers 422

T-ADM-06-N1 An unknown song
    When the admin sends POST /admin/songs/${MISSING_ID}/credits
    ...    json={"credits": [{"person_id": ${CATALOG.person_id}, "role": "writer"}]}
    Then the API answers 404

T-ADM-06-E1 An empty list
    When the admin sends POST /admin/songs/${CATALOG.song_id}/credits    json={"credits": []}
    Then the API answers 422

T-ADM-06-F1 A listener
    When the stranger sends POST /admin/songs/${CATALOG.song_id}/credits
    ...    json={"credits": [{"person_id": ${CATALOG.person_id}, "role": "writer"}]}
    Then the API answers 403 forbidden

T-ADM-06-U1 No token
    When anon sends POST /admin/songs/1/credits    json={"credits": [{"person_id": 1, "role": "writer"}]}
    Then the API answers 401 unauthorized
