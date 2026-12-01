*** Settings ***
Documentation    T-PLT-05 ``DELETE /playlists/{id}/tracks/{position}`` · Covers: PLT-10, PLT-12, PLT-13
...              T-PLT-06 ``DELETE /playlists/{id}/tracks?track_id=`` · Covers: PLT-11, PLT-12
...              Auth: owner, editor. Each case removes entries of its own ``pl_fresh``.

Resource         runlist.resource

Name             T-PLT-05 T-PLT-06 Remove entries


*** Test Cases ***
T-PLT-05-H1 Remove the first entry
    Given a fresh shared playlist
    VAR    ${etag}    ${PL_FRESH.etag}
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks/1    If-Match=${etag}
    Then the API answers 200
    And the body matches the entry-removed schema
    And the value of removed.position is 1
    And the value of removed.track_id is ${CATALOG.t1}
    And the ETag differs from ${etag}
    And the playlist ${PL_FRESH} holds ${CATALOG.t2}, ${CATALOG.t3}

T-PLT-05-H2 An editor removes
    Given a fresh shared playlist
    When the editor sends DELETE /playlists/${PL_FRESH}/tracks/3    If-Match=${PL_FRESH.etag}
    Then the API answers 200
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t2}

T-PLT-05-P2 No If-Match
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks/1
    Then the API answers 428 precondition_required

T-PLT-05-P1 A stale version
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks/1    If-Match=${STALE}
    Then the API answers 412 precondition_failed

T-PLT-05-F1 A viewer can't remove
    Given a fresh shared playlist
    When the viewer sends DELETE /playlists/${PL_FRESH}/tracks/1    If-Match=${PL_FRESH.etag}
    Then the API answers 403 forbidden

T-PLT-05-N2 A stranger, private playlist
    Given a fresh shared playlist
    When the stranger sends DELETE /playlists/${PL_FRESH}/tracks/1    If-Match=${PL_FRESH.etag}
    Then the API answers 404

T-PLT-05-N1 No entry at that position
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks/9    If-Match=${PL_FRESH.etag}
    Then the API answers 404 not_found

T-PLT-05-N1b An unknown playlist
    When the owner sends DELETE /playlists/${MISSING_ID}/tracks/1    If-Match=${STALE}
    Then the API answers 404

T-PLT-05-I1 A position of the wrong type
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks/abc    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-05-U1 No token
    When anon sends DELETE /playlists/${PL_PUBLIC}/tracks/1    If-Match=${STALE}
    Then the API answers 401 unauthorized

T-PLT-06-H1 Remove both occurrences
    Given a fresh shared playlist    tracks=${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t1}, ${CATALOG.t3}
    VAR    ${etag}    ${PL_FRESH.etag}
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks?track_id=${CATALOG.t1}    If-Match=${etag}
    Then the API answers 200
    And the body matches the track-removed schema
    And the value of removed is 2
    And the ETag differs from ${etag}
    And the playlist ${PL_FRESH} holds ${CATALOG.t2}, ${CATALOG.t3}

T-PLT-06-H2 A track that isn't in the playlist
    [Documentation]    Q-T-03: the test expects ``200`` with ``removed`` 0.
    Given a fresh shared playlist    tracks=${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t1}, ${CATALOG.t3}
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks?track_id=${CATALOG.t5}    If-Match=${PL_FRESH.etag}
    Then the API answers 200
    And the value of removed is 0

T-PLT-06-P2 No If-Match
    Given a fresh shared playlist    tracks=${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t1}, ${CATALOG.t3}
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks?track_id=${CATALOG.t1}
    Then the API answers 428 precondition_required

T-PLT-06-P1 A stale version
    Given a fresh shared playlist    tracks=${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t1}, ${CATALOG.t3}
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks?track_id=${CATALOG.t1}    If-Match=${STALE}
    Then the API answers 412 precondition_failed

T-PLT-06-F1 A viewer can't remove
    Given a fresh shared playlist    tracks=${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t1}, ${CATALOG.t3}
    When the viewer sends DELETE /playlists/${PL_FRESH}/tracks?track_id=${CATALOG.t1}    If-Match=${PL_FRESH.etag}
    Then the API answers 403 forbidden

T-PLT-06-N2 A stranger, private playlist
    Given a fresh shared playlist    tracks=${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t1}, ${CATALOG.t3}
    When the stranger sends DELETE /playlists/${PL_FRESH}/tracks?track_id=${CATALOG.t1}    If-Match=${PL_FRESH.etag}
    Then the API answers 404

T-PLT-06-I1 A track ID of the wrong type
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks?track_id=abc    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-06-I2 A track ID that isn't positive
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks?track_id=0    If-Match=${PL_FRESH.etag}
    Then the API answers 422

T-PLT-06-E1 An empty parameter
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/tracks?track_id=    If-Match=${PL_FRESH.etag}
    Then the API answers 400 bad_request

T-PLT-06-U1 No token
    When anon sends DELETE /playlists/${PL_PUBLIC}/tracks?track_id=${CATALOG.t1}    If-Match=${STALE}
    Then the API answers 401 unauthorized
