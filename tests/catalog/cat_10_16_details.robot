*** Settings ***
Documentation    T-CAT-10 ``GET /tracks/{id}`` · T-CAT-11 ``/songs/{id}`` · T-CAT-12 ``…/recordings``
...              · T-CAT-13 ``/people/{id}`` · T-CAT-14 ``/genres`` · T-CAT-15 ``/genres/{id}/albums``
...              · T-CAT-16 ``/labels/{slug}``. Auth: – · Covers: CAT-09 to CAT-16

Resource         runlist.resource

Name             T-CAT-10 to T-CAT-16 Tracks, songs, people, genres, labels


*** Test Cases ***
T-CAT-10-H1 Track details
    When anon sends GET /tracks/${CATALOG.t2}
    Then the API answers 200
    And the body matches the track-detail schema
    And the value of name is Something
    And the body has song
    And the value of album.title is Abbey Road
    And the body has artist
    And the value of composer contains George Harrison

T-CAT-10-N1 An unknown track
    When anon sends GET /tracks/${MISSING_ID}
    Then the API answers 404

T-CAT-10-I1 An ID of the wrong type
    When anon sends GET /tracks/abc
    Then the API answers 400 bad_request

T-CAT-11-H1 A song with its credits
    When anon sends GET /songs/${CATALOG.song_id}
    Then the API answers 200
    And the body matches the song-detail schema
    And the value of title is Something
    And the item of credits with name George Harrison has role equal to writer

T-CAT-11-N1 An unknown song
    When anon sends GET /songs/${MISSING_ID}
    Then the API answers 404

T-CAT-11-I1 An ID of the wrong type
    When anon sends GET /songs/abc
    Then the API answers 400 bad_request

T-CAT-12-H1 Every recording of a song
    When anon sends GET /songs/${CATALOG.song_id}/recordings
    Then the API answers 200
    And the body matches the recordings schema
    And the list song.credits is not empty
    And the item with track_id ${CATALOG.t2} has album_title equal to Abbey Road
    And the item with track_id ${CATALOG.t2} has release_year equal to 1969

T-CAT-12-N1 An unknown song
    When anon sends GET /songs/${MISSING_ID}/recordings
    Then the API answers 404

T-CAT-12-I1 An ID of the wrong type
    When anon sends GET /songs/abc/recordings
    Then the API answers 400 bad_request

T-CAT-13-H1 A person's page
    When anon sends GET /people/${CATALOG.person_id}
    Then the API answers 200
    And the body matches the person-detail schema
    And the value of name is George Harrison
    And the list bands[].artist.name contains The Beatles
    And the list credits[].title contains Something

T-CAT-13-N1 An unknown person
    When anon sends GET /people/${MISSING_ID}
    Then the API answers 404

T-CAT-13-I1 An ID of the wrong type
    When anon sends GET /people/abc
    Then the API answers 400 bad_request

T-CAT-14-H1 The genre tree
    When anon sends GET /genres
    Then the API answers 200
    And the body matches the genre-tree schema
    And the list [].name contains Rock
    And the genre tree holds every genre once

T-CAT-15-H1 Albums in a genre and its subgenres
    When anon sends GET /genres/${CATALOG.genre_id}/albums
    Then the API answers 200
    And the body matches the album-page schema
    And some page of the list holds ${CATALOG.album_id} in items[].album_id

T-CAT-15-H2 Primary genre only
    Given anon sends GET /genres/${CATALOG.genre_id}/albums
    ${all}    Response Value    total
    When anon sends GET /genres/${CATALOG.genre_id}/albums?primary_only=true
    Then the API answers 200
    And the value of total is at most ${all}

T-CAT-15-N1 An unknown genre
    When anon sends GET /genres/${MISSING_ID}/albums
    Then the API answers 404

T-CAT-15-I1 Values of the wrong type
    When anon sends GET /genres/abc/albums
    Then the API answers 400 bad_request
    When anon sends GET /genres/${CATALOG.genre_id}/albums?primary_only=maybe
    Then the API answers 400 bad_request

T-CAT-16-H1 A label with its albums
    When anon sends GET /labels/${CATALOG.label_slug}
    Then the API answers 200
    And the body matches the label-detail schema
    And the value of name is Apple
    And the list albums.items[].title contains Abbey Road

T-CAT-16-N1 An unknown label
    When anon sends GET /labels/${MISSING}
    Then the API answers 404
