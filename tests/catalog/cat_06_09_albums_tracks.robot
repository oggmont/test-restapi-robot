*** Settings ***
Documentation    T-CAT-06 ``GET /albums/{id}`` · T-CAT-07 ``…/tracks`` · T-CAT-08 ``GET /tracks?q=``
...              · T-CAT-09 ``GET /tracks/random``. Auth: – · Covers: CAT-06, CAT-08, CAT-17, G-05, G-12, DB-06, DB-08

Resource         runlist.resource

Name             T-CAT-06 to T-CAT-09 Albums and tracks


*** Test Cases ***
T-CAT-06-H1 An album by ID
    Given anon sends GET /artists/${CATALOG.band}/albums/${CATALOG.album_slug}
    ${by_url}    Response Value    @
    When anon sends GET /albums/${CATALOG.album_id}
    Then the API answers 200
    And the body matches the album-detail schema
    And the value of @ is ${by_url}
    And the body has no is_saved_by_me

T-CAT-06-H2 With a token
    Given a fresh user
    And the fresh user saves the album ${CATALOG.album_id}
    When the fresh user sends GET /albums/${CATALOG.album_id}
    Then the API answers 200
    And the value of is_saved_by_me is true

T-CAT-06-N1 An unknown ID
    When anon sends GET /albums/${MISSING_ID}
    Then the API answers 404 not_found

T-CAT-06-I1 An ID of the wrong type
    When anon sends GET /albums/abc
    Then the API answers 400 bad_request

T-CAT-07-H1 The track listing
    Given anon sends GET /albums/${CATALOG.album_id}
    ${track_count}    Response Value    track_count
    When anon sends GET /albums/${CATALOG.album_id}/tracks
    Then the API answers 200
    And the body matches the album-track-list schema
    And the items are ordered by disc_number, track_number
    And the value of items[0].name is Come Together
    And the value of total is ${track_count}
    And every item has the keys track_id, name, duration, composer, song_id

T-CAT-07-N1 An unknown album
    When anon sends GET /albums/${MISSING_ID}/tracks
    Then the API answers 404

T-CAT-07-I1 An ID of the wrong type
    When anon sends GET /albums/abc/tracks
    Then the API answers 400 bad_request

T-CAT-08-H1 Search by artist name
    When anon sends GET /tracks?q=daft punk
    Then the API answers 200
    And the body matches the track-search schema
    And the value of query is daft punk
    And the value of total is at least 1
    And every item has the keys track_id, name, duration_ms, duration, artists, album, score
    And every item matches contains(artists, 'Daft Punk') || album.artist_slug == 'daft-punk' || contains(name, 'Daft Punk')

T-CAT-08-H2 Search by album title
    When anon sends GET /tracks?q=abbey road&limit=100
    Then the API answers 200
    And the list items[].track_id contains ${CATALOG.t1}

T-CAT-08-H3 Accent-insensitive
    When anon sends GET /tracks?q=jose jose&limit=100
    Then the API answers 200
    And the list items[].artists[] contains José José

T-CAT-08-H4 Paging
    When anon sends GET /tracks?q=the&limit=2&offset=2
    Then the API answers 200
    And the list items has 2 items
    And the value of total is at least 3

T-CAT-08-H5 is_liked with a token
    Given a fresh user
    And the fresh user likes the track ${CATALOG.t1}
    When the fresh user sends GET /tracks?q=come together&limit=100
    Then the API answers 200
    And the item with track_id ${CATALOG.t1} has is_liked equal to true

T-CAT-08-H6 No match
    When anon sends GET /tracks?q=zzqqxx${RUN}
    Then the API answers 200
    And the page is empty

T-CAT-08-E1 One character
    When anon sends GET /tracks?q=a
    Then the API answers 422 query_too_short

T-CAT-08-E2 Empty or blank
    When anon sends GET /tracks?q=
    Then the API answers 422
    When anon sends GET /tracks?q=%20%20
    Then the API answers 422

T-CAT-08-I1 Too long
    When anon sends GET /tracks?q=${{'x' * 101}}
    Then the API answers 422

T-CAT-08-I2 Paging out of range
    When anon sends GET /tracks?q=daft&limit=0
    Then the API answers 422

T-CAT-09-H1 Random tracks
    When anon sends GET /tracks/random
    Then the API answers 200
    And the body matches the track-sample schema
    And the list items has 20 items
    And the list items[].track_id holds distinct values
    And the body has no total

T-CAT-09-H2 Limit
    When anon sends GET /tracks/random?limit=5
    Then the API answers 200
    And the list items has 5 items

T-CAT-09-H3 Exclude
    When anon sends GET /tracks/random?limit=50&exclude=${CATALOG.t1},${CATALOG.t2}
    Then the API answers 200
    And the list items[].track_id does not contain ${CATALOG.t1}
    And the list items[].track_id does not contain ${CATALOG.t2}

T-CAT-09-H4 is_liked with a token
    Given a fresh user
    When the fresh user sends GET /tracks/random
    Then the API answers 200
    And every item has the keys is_liked

T-CAT-09-I1 A limit out of range
    When anon sends GET /tracks/random?limit=0
    Then the API answers 422
    When anon sends GET /tracks/random?limit=101
    Then the API answers 422

T-CAT-09-I2 Values of the wrong type
    When anon sends GET /tracks/random?limit=abc
    Then the API answers 400 bad_request
    When anon sends GET /tracks/random?exclude=abc
    Then the API answers 400 bad_request

T-CAT-09-E1 An empty exclude
    When anon sends GET /tracks/random?exclude=
    Then the API answers 200
