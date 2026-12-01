*** Settings ***
Documentation    ``POST /playlists`` · Auth: ✓ · Covers: PL-02 to PL-05, PL-21, G-03, G-04, G-10
...
...              Playlists the requests create are deleted after each test by the resource tracker.

Resource         runlist.resource

Name             T-PL-01 Create a playlist


*** Test Cases ***
T-PL-01-H1 Create a playlist with tracks
    When the owner sends POST /playlists
    ...    json={"name": "Sunday ${RUN}", "description": "Coffee and vinyl.", "track_ids": [${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}]}
    Then the API answers 201
    And the body matches the playlist-detail schema
    ${id}    Response Value    playlist_id
    And the Location header ends with /api/v1/playlists/${id}
    And the header ETag matches ^"\\d+"$
    And the value of visibility is private
    And the value of share_token is a UUID
    And the value of owner.username is ${OWNER}
    And the value of track_count is 3
    And the value of follower_count is 0
    And the value of is_collaborative is false
    And the playlist ${id} holds ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}

T-PL-01-H2 Name only
    When the owner sends POST /playlists    json={"name": "Empty ${RUN}"}
    Then the API answers 201
    And the value of track_count is 0

T-PL-01-H3 An empty track list is allowed
    When the owner sends POST /playlists    json={"name": "Empty ${RUN}", "track_ids": []}
    Then the API answers 201
    And the value of track_count is 0

T-PL-01-I1 Visibility can't be chosen
    When the owner sends POST /playlists    json={"name": "Shown ${RUN}", "visibility": "public"}
    Then the API answers 422 visibility_follows_favorites

T-PL-01-I2 An unknown track creates nothing
    Given a fresh user
    When the fresh user sends POST /playlists    json={"name": "Ghost ${RUN}", "track_ids": [${MISSING_ID}]}
    Then the API answers 422 unknown_track
    When the fresh user sends GET /me
    Then the value of owned_playlist_count is 0

T-PL-01-I3 A track ID that isn't positive
    When the owner sends POST /playlists    json={"name": "Zero ${RUN}", "track_ids": [0]}
    Then the API answers 422
    And the error names the field track_ids
    When the owner sends POST /playlists    json={"name": "Negative ${RUN}", "track_ids": [-1]}
    Then the API answers 422
    And the error names the field track_ids

T-PL-01-I4 Too long, or a bad URL
    When the owner sends POST /playlists    json={"name": "${{'x' * 121}}"}
    Then the API answers 422
    And the error names the field name
    When the owner sends POST /playlists    json={"name": "Long ${RUN}", "description": "${{'x' * 2001}}"}
    Then the API answers 422
    And the error names the field description
    When the owner sends POST /playlists    json={"name": "Cover ${RUN}", "cover_url": "ftp://x"}
    Then the API answers 422
    And the error names the field cover_url

T-PL-01-I5 track_ids of the wrong type
    When the owner sends POST /playlists    json={"name": "Typed ${RUN}", "track_ids": "abc"}
    Then the API answers 400 bad_request

T-PL-01-I6 Malformed JSON
    When the owner sends POST /playlists    data={"name":
    Then the API answers 400 bad_request

T-PL-01-L1 More than 20 tracks
    When the owner sends POST /playlists    json={"name": "Full ${RUN}", "track_ids": ${CATALOG.t_many}}
    Then the API answers 422 playlist_full

T-PL-01-L2 The 21st owned playlist
    Given a fresh user who owns 20 playlists
    When the fresh user sends POST /playlists    json={"name": "One too many ${RUN}"}
    Then the API answers 422 playlist_limit_reached
    When the fresh user sends GET /me
    Then the value of owned_playlist_count is 20

T-PL-01-E1 Empty object
    When the owner sends POST /playlists    json={}
    Then the API answers 422 validation_failed
    And the error names the field name

T-PL-01-E2 A blank name
    When the owner sends POST /playlists    json={"name": ""}
    Then the API answers 422
    And the error names the field name
    When the owner sends POST /playlists    json={"name": "${SPACE}${SPACE}${SPACE}"}
    Then the API answers 422
    And the error names the field name

T-PL-01-E3 No body
    When the owner sends POST /playlists
    Then the API answers 400 bad_request

T-PL-01-U1 No token
    When anon sends POST /playlists    json={"name": "x"}
    Then the API answers 401 unauthorized
