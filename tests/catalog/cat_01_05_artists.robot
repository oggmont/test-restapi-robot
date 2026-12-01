*** Settings ***
Documentation    T-CAT-01 ``GET /artists`` · T-CAT-02 ``/artists/{slug}`` · T-CAT-03 ``…/albums``
...              · T-CAT-04 ``…/members`` · T-CAT-05 ``…/albums/{album_slug}``. Auth: – · Covers: CAT-01 to CAT-07, CAT-17
...
...              The Beatles, Pink Floyd and José José are written by hand in the seed: their facts are stable.

Resource         runlist.resource

Name             T-CAT-01 to T-CAT-05 Artists


*** Test Cases ***
T-CAT-01-H1 List artists, sorted by name
    When anon sends GET /artists?limit=100
    Then the API answers 200
    And the body matches the artist-page schema
    And the page echoes limit 100 and offset 0
    And the values of items[].name are in ascending order

T-CAT-01-H2 Filter by type and country
    When anon sends GET /artists?type=group&country=GB&limit=100
    Then the API answers 200
    And the list items[].slug contains ${CATALOG.band}
    And every item has artist_type equal to group
    And every item has country_code equal to GB

T-CAT-01-H3 Sort by followers
    When anon sends GET /artists?sort=followers&limit=100
    Then the API answers 200
    And the values of items[].follower_count are in descending order

T-CAT-01-I1 A country that isn't two letters
    When anon sends GET /artists?country=GBR
    Then the API answers 422

T-CAT-01-I2 An unknown sort
    When anon sends GET /artists?sort=bogus
    Then the API answers 422

T-CAT-01-I3 An unknown type
    [Documentation]    Q-T-05: ``422``, or ``200`` with no items; the answer is recorded as a tag.
    When anon sends GET /artists?type=bogus
    Then the API answers 422 or an empty page

T-CAT-01-I4 Paging out of range
    When anon sends GET /artists?limit=101
    Then the API answers 422

T-CAT-01-E1 An empty filter
    When anon sends GET /artists?country=
    Then the API answers 422

T-CAT-02-H1 An artist page
    When anon sends GET /artists/${CATALOG.band}
    Then the API answers 200
    And the body matches the artist-detail schema
    And the value of name is The Beatles
    And the value of artist_type is group
    And the value of country_code is GB
    And the value of formed_year is 1960
    And the value of disbanded_year is 1970
    And the body has album_count
    And the body has track_count
    And the body has follower_count
    And the body has no is_followed_by_me

T-CAT-02-H2 With a token
    Given a fresh user
    When the fresh user sends GET /artists/${CATALOG.band}
    Then the API answers 200
    And the value of is_followed_by_me is false

T-CAT-02-N1 An unknown slug
    When anon sends GET /artists/${MISSING}
    Then the API answers 404 not_found

T-CAT-03-H1 Discography, by release date
    When anon sends GET /artists/${CATALOG.band}/albums?limit=100
    Then the API answers 200
    And the body matches the artist-album-page schema
    And the item with slug ${CATALOG.album_slug} has role equal to main
    And the values of items[].release_date are in ascending order

T-CAT-03-H2 Filter by type
    When anon sends GET /artists/${CATALOG.band}/albums?type=studio&limit=100
    Then the API answers 200
    And every item has album_type equal to studio

T-CAT-03-N1 An unknown artist
    When anon sends GET /artists/${MISSING}/albums
    Then the API answers 404 not_found

T-CAT-03-I1 An unknown type
    [Documentation]    Q-T-05: ``422``, or ``200`` with no items; the answer is recorded as a tag.
    When anon sends GET /artists/${CATALOG.band}/albums?type=bogus
    Then the API answers 422 or an empty page

T-CAT-04-H1 A band's line-up, one row per stint
    When anon sends GET /artists/${CATALOG.band2}/members
    Then the API answers 200
    And the body matches the member-list schema
    And the list items[?name=='Richard Wright'] has 2 items
    And the item of items[?name=='Richard Wright'] with joined_year 1965 has left_year equal to 1979
    And the item of items[?name=='Richard Wright'] with joined_year 1987 has left_year equal to 2008
    And every item has the keys person_id, name, roles, joined_year, left_year

T-CAT-04-H2 A solo artist
    When anon sends GET /artists/${CATALOG.solo}/members
    Then the API answers 200
    And the list items[].name is José José

T-CAT-04-N1 An unknown artist
    When anon sends GET /artists/${MISSING}/members
    Then the API answers 404 not_found

T-CAT-05-H1 An album by its URL
    When anon sends GET /artists/${CATALOG.band}/albums/${CATALOG.album_slug}
    Then the API answers 200
    And the body matches the album-detail schema
    And the value of album_id is ${CATALOG.album_id}
    And the value of title is Abbey Road
    And the value of release_date is 1969-09-26
    And the value of album_type is studio
    And the value of label.name is Apple
    And the value of artist.slug is ${CATALOG.band}
    And the list artists is not empty
    And the list genres is not empty
    And the body has track_count

T-CAT-05-N1 An unknown album slug
    When anon sends GET /artists/${CATALOG.band}/albums/${MISSING}
    Then the API answers 404

T-CAT-05-N1b An album of another artist
    When anon sends GET /artists/${CATALOG.band2}/albums/${CATALOG.album_slug}
    Then the API answers 404

T-CAT-05-N1c An unknown artist
    When anon sends GET /artists/${MISSING}/albums/${CATALOG.album_slug}
    Then the API answers 404
