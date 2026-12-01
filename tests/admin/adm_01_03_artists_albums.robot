*** Settings ***
Documentation    T-ADM-01 ``POST /admin/artists`` · T-ADM-02 ``PATCH /admin/artists/{id}`` · T-ADM-03
...              ``POST /admin/albums``. Auth: curator · Covers: ADM-01 to ADM-06, ADM-10, ADM-11, ADM-14
...
...              Opt-in (tag ``admin``): the rows these tests create can't be deleted through the API.
...              Their names contain the run ID; ``make stack-reset`` removes them. Every negative
...              request is otherwise valid, with exactly one thing wrong.

Resource         runlist.resource

Test Setup       Given the admin is signed in

Test Tags        admin

Name             T-ADM-01 to T-ADM-03 Catalog administration: artists and albums


*** Test Cases ***
T-ADM-01-H1 Create an artist, slug generated
    When the admin sends POST /admin/artists
    ...    json={"name": "Test Artist ${RUN}", "artist_type": "group", "country_code": "MX"}
    Then the API answers 201
    And the Location header ends with /api/v1/artists/test-artist-${RUN}
    And the value of slug is test-artist-${RUN}
    When anon sends GET /artists/test-artist-${RUN}
    Then the API answers 200
    And the value of name is Test Artist ${RUN}

T-ADM-01-H2 A curator can write the catalog
    [Tags]    p3
    Given a fresh user
    And the fresh user is promoted to curator
    When the fresh user sends POST /admin/artists    json={"name": "Curator Artist ${RUN}", "artist_type": "solo"}
    Then the API answers 201

T-ADM-01-C1 The slug is taken
    When the admin sends POST /admin/artists
    ...    json={"name": "Copycat ${RUN}", "artist_type": "group", "slug": "${CATALOG.band}"}
    Then the API answers 409 slug_taken

T-ADM-01-I1 An unknown type or country
    When the admin sends POST /admin/artists    json={"name": "Bogus ${RUN}", "artist_type": "bogus"}
    Then the API answers 422
    When the admin sends POST /admin/artists
    ...    json={"name": "Nowhere ${RUN}", "artist_type": "group", "country_code": "ZZ"}
    Then the API answers 422

T-ADM-01-I2 Disbanded before formed
    When the admin sends POST /admin/artists
    ...    json={"name": "Backwards ${RUN}", "artist_type": "group", "formed_year": 2000, "disbanded_year": 1990}
    Then the API answers 422

T-ADM-01-I3 A bad slug, a bad URL
    When the admin sends POST /admin/artists
    ...    json={"name": "Slug ${RUN}", "artist_type": "group", "slug": "Not A Slug"}
    Then the API answers 422
    And the error names the field slug
    When the admin sends POST /admin/artists
    ...    json={"name": "Image ${RUN}", "artist_type": "group", "image_url": "ftp://x"}
    Then the API answers 422
    And the error names the field image_url

T-ADM-01-E1 Empty object, blank name
    When the admin sends POST /admin/artists    json={}
    Then the API answers 422
    And the error names the field name
    When the admin sends POST /admin/artists    json={"name": "", "artist_type": "group"}
    Then the API answers 422
    And the error names the field name

T-ADM-01-E2 No body
    When the admin sends POST /admin/artists
    Then the API answers 400 bad_request

T-ADM-01-F1 A listener
    When the stranger sends POST /admin/artists    json={"name": "Listener ${RUN}", "artist_type": "group"}
    Then the API answers 403 forbidden

T-ADM-01-U1 No token
    When anon sends POST /admin/artists    json={"name": "Anon ${RUN}", "artist_type": "group"}
    Then the API answers 401 unauthorized

T-ADM-02-H1 Renaming keeps the slug
    Given an artist created by the admin
    When the admin sends PATCH /admin/artists/${ARTIST}    json={"name": "Renamed ${RUN} ${ARTIST.id}"}
    Then the API answers 200
    And the value of name is Renamed ${RUN} ${ARTIST.id}
    And the value of slug is ${ARTIST.slug}

T-ADM-02-H2 slug null regenerates it from the name
    Given an artist created by the admin
    And the admin sends PATCH /admin/artists/${ARTIST}    json={"name": "Renamed ${RUN} ${ARTIST.id}"}
    When the admin sends PATCH /admin/artists/${ARTIST}    json={"slug": null}
    Then the API answers 200
    And the value of slug is renamed-${RUN}-${ARTIST.id}

T-ADM-02-N1 An unknown artist
    When the admin sends PATCH /admin/artists/${MISSING_ID}    json={"name": "x"}
    Then the API answers 404

T-ADM-02-I1 A blank name, a bad slug
    Given an artist created by the admin
    When the admin sends PATCH /admin/artists/${ARTIST}    json={"name": ""}
    Then the API answers 422
    When the admin sends PATCH /admin/artists/${ARTIST}    json={"slug": "Bad Slug"}
    Then the API answers 422

T-ADM-02-I2 An ID of the wrong type
    When the admin sends PATCH /admin/artists/abc    json={"name": "x"}
    Then the API answers 400 bad_request

T-ADM-02-E1 No body
    Given an artist created by the admin
    When the admin sends PATCH /admin/artists/${ARTIST}
    Then the API answers 400 bad_request

T-ADM-02-F1 A listener
    Given an artist created by the admin
    When the stranger sends PATCH /admin/artists/${ARTIST}    json={"name": "x"}
    Then the API answers 403 forbidden

T-ADM-02-U1 No token
    When anon sends PATCH /admin/artists/1    json={"name": "x"}
    Then the API answers 401 unauthorized

T-ADM-03-H1 An album with its artists and genres
    Given an artist created by the admin
    When the admin sends POST /admin/albums
    ...    json={"title": "Test Album ${RUN}", "artist_id": ${ARTIST.id}, "album_type": "studio", "release_date": "2003-11-17", "artists": [{"artist_id": ${ARTIST.id}, "role": "main"}], "genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}]}
    Then the API answers 201
    ${album}    Response Value    album_id
    And the Location header ends with /api/v1/albums/${album}
    When anon sends GET /albums/${album}
    Then the API answers 200
    And the list artists[].artist_id contains ${ARTIST.id}
    And the list genres is not empty

T-ADM-03-I1 Two primary genres
    [Tags]    known-issue    F-10
    Given an artist created by the admin
    When the admin sends POST /admin/albums
    ...    json={"title": "Two primaries ${RUN}", "artist_id": ${ARTIST.id}, "artists": [{"artist_id": ${ARTIST.id}, "role": "main"}], "genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}, {"genre_id": ${CATALOG.other_genre_id}, "is_primary": true}]}
    Then the API answers 422 multiple_primary_genres

T-ADM-03-I2 No primary genre
    [Documentation]    Checked at commit.
    Given an artist created by the admin
    When the admin sends POST /admin/albums
    ...    json={"title": "No primary ${RUN}", "artist_id": ${ARTIST.id}, "artists": [{"artist_id": ${ARTIST.id}, "role": "main"}], "genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": false}]}
    Then the API answers 422

T-ADM-03-I3 An unknown artist
    When the admin sends POST /admin/albums
    ...    json={"title": "Orphan ${RUN}", "artist_id": ${MISSING_ID}, "artists": [{"artist_id": ${MISSING_ID}, "role": "main"}], "genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}]}
    Then the API answers 422

T-ADM-03-I4 release_year doesn't match release_date
    [Tags]    known-issue    F-09
    Given an artist created by the admin
    When the admin sends POST /admin/albums
    ...    json={"title": "Mismatch ${RUN}", "artist_id": ${ARTIST.id}, "release_date": "2003-11-17", "release_year": 1999, "artists": [{"artist_id": ${ARTIST.id}, "role": "main"}], "genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}]}
    Then the API answers 422

T-ADM-03-E1 Empty artists
    Given an artist created by the admin
    When the admin sends POST /admin/albums
    ...    json={"title": "No artists ${RUN}", "artist_id": ${ARTIST.id}, "artists": [], "genres": [{"genre_id": ${CATALOG.genre_id}, "is_primary": true}]}
    Then the API answers 422

T-ADM-03-E2 Empty object
    When the admin sends POST /admin/albums    json={}
    Then the API answers 422
    And the error names the fields title, artist_id

T-ADM-03-F1 A listener
    When the stranger sends POST /admin/albums    json={"title": "x", "artist_id": 1}
    Then the API answers 403 forbidden

T-ADM-03-U1 No token
    When anon sends POST /admin/albums    json={"title": "x", "artist_id": 1}
    Then the API answers 401 unauthorized
