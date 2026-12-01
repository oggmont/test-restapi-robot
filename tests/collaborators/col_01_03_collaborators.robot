*** Settings ***
Documentation    T-COL-01 ``GET /playlists/{id}/collaborators`` · Auth: owner, collaborators · Covers: COL-01
...              T-COL-02 ``PUT /playlists/{id}/collaborators/{username}`` · Auth: owner · Covers: COL-02 to COL-05
...              T-COL-03 ``DELETE /playlists/{id}/collaborators/{username}`` · Auth: owner, self · Covers: COL-06, COL-07

Resource         runlist.resource

Name             T-COL Collaborators


*** Test Cases ***
T-COL-01-H1 The owner lists the collaborators
    When the owner sends GET /playlists/${PL_SHARED}/collaborators
    Then the API answers 200
    And the body matches the collaborator-list schema
    And the item with username ${EDITOR} has role equal to editor
    And the item with username ${VIEWER} has role equal to viewer
    And every item has the keys display_name, added_at

T-COL-01-H2 Collaborators can list them
    When the editor sends GET /playlists/${PL_SHARED}/collaborators
    Then the API answers 200
    And the list items[].username contains all of ${EDITOR}, ${VIEWER}
    When the viewer sends GET /playlists/${PL_SHARED}/collaborators
    Then the API answers 200
    And the list items[].username contains all of ${EDITOR}, ${VIEWER}

T-COL-01-F1 A stranger, public playlist
    When the stranger sends GET /playlists/${PL_PUBLIC}/collaborators
    Then the API answers 403 forbidden

T-COL-01-N2 A stranger, private playlist
    When the stranger sends GET /playlists/${PL_SHARED}/collaborators
    Then the API answers 404

T-COL-01-N1 An unknown playlist
    When the owner sends GET /playlists/${MISSING_ID}/collaborators
    Then the API answers 404

T-COL-01-I1 An ID of the wrong type
    When the owner sends GET /playlists/abc/collaborators
    Then the API answers 400 bad_request

T-COL-01-E1 No collaborators
    When the owner sends GET /playlists/${PL_PRIVATE}/collaborators
    Then the API answers 200
    And the page is empty

T-COL-01-U1 No token
    [Tags]    known-issue    F-06
    When anon sends GET /playlists/${PL_PUBLIC}/collaborators
    Then the API answers 401 unauthorized

T-COL-02-H1 Add a viewer
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={"role": "viewer"}
    Then the API answers 201
    And the body matches the collaborator schema
    When the owner sends GET /playlists/${PL_FRESH}/collaborators
    Then the item with username ${STRANGER} has role equal to viewer
    When the stranger sends GET /playlists/${PL_FRESH}
    Then the API answers 200

T-COL-02-H2 Change the role
    Given a fresh shared playlist
    And the owner makes the stranger viewer of the playlist ${PL_FRESH}
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={"role": "editor"}
    Then the API answers 200
    And the value of role is editor

T-COL-02-H3 The same role again
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${EDITOR}    json={"role": "editor"}
    Then the API answers 200
    And the value of role is editor

T-COL-02-I1 An invalid role
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={"role": "owner"}
    Then the API answers 422
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={"role": "admin"}
    Then the API answers 422

T-COL-02-I2 The owner can't be a collaborator
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${OWNER}    json={"role": "viewer"}
    Then the API answers 422 owner_as_collaborator

T-COL-02-I3 Malformed JSON
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    data={"role":
    Then the API answers 400 bad_request

T-COL-02-N1 An unknown user
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${MISSING}    json={"role": "viewer"}
    Then the API answers 404 not_found

T-COL-02-N1b An unknown playlist
    When the owner sends PUT /playlists/${MISSING_ID}/collaborators/${STRANGER}    json={"role": "viewer"}
    Then the API answers 404

T-COL-02-F1 An editor can't add
    Given a fresh shared playlist
    When the editor sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={"role": "viewer"}
    Then the API answers 403 forbidden

T-COL-02-N2 A stranger, private playlist
    Given a fresh shared playlist
    When the stranger sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={"role": "viewer"}
    Then the API answers 404

T-COL-02-E1 Empty object, blank role
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={}
    Then the API answers 422
    And the error names the field role
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}    json={"role": ""}
    Then the API answers 422
    And the error names the field role

T-COL-02-E2 No body
    Given a fresh shared playlist
    When the owner sends PUT /playlists/${PL_FRESH}/collaborators/${STRANGER}
    Then the API answers 400 bad_request

T-COL-02-U1 No token
    When anon sends PUT /playlists/${PL_SHARED}/collaborators/${STRANGER}    json={"role": "viewer"}
    Then the API answers 401 unauthorized

T-COL-03-H1 The owner removes a collaborator
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/collaborators/${VIEWER}
    Then the API answers 204
    When the owner sends GET /playlists/${PL_FRESH}/collaborators
    Then the list items[].username does not contain ${VIEWER}
    When the viewer sends GET /playlists/${PL_FRESH}
    Then the API answers 404

T-COL-03-H2 A collaborator leaves
    Given a fresh shared playlist
    When the editor sends DELETE /playlists/${PL_FRESH}/collaborators/${EDITOR}
    Then the API answers 204

T-COL-03-H3 A removed editor's entries stay
    [Documentation]    COL-07: the entry stays, still added by the editor.
    Given a fresh shared playlist
    And the editor adds the tracks ${CATALOG.t4} to the playlist ${PL_FRESH}
    When the owner sends DELETE /playlists/${PL_FRESH}/collaborators/${EDITOR}
    Then the API answers 204
    When the owner sends GET /playlists/${PL_FRESH}/tracks
    Then the entries are ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t4}
    And the item with position 4 has added_by.username equal to ${EDITOR}

T-COL-03-F1 An editor removes someone else
    Given a fresh shared playlist
    When the editor sends DELETE /playlists/${PL_FRESH}/collaborators/${VIEWER}
    Then the API answers 403 forbidden

T-COL-03-N1 An unknown user
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/collaborators/${MISSING}
    Then the API answers 404 not_found

T-COL-03-N1b The user isn't a collaborator
    [Documentation]    Q-T-04: the test expects ``404``.
    [Tags]    known-issue    F-07
    Given a fresh shared playlist
    When the owner sends DELETE /playlists/${PL_FRESH}/collaborators/${STRANGER}
    Then the API answers 404

T-COL-03-N2 A stranger, private playlist
    Given a fresh shared playlist
    When the stranger sends DELETE /playlists/${PL_FRESH}/collaborators/${VIEWER}
    Then the API answers 404

T-COL-03-I1 An ID of the wrong type
    When the owner sends DELETE /playlists/abc/collaborators/${VIEWER}
    Then the API answers 400 bad_request

T-COL-03-U1 No token
    When anon sends DELETE /playlists/${PL_SHARED}/collaborators/${VIEWER}
    Then the API answers 401 unauthorized
