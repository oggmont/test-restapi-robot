*** Settings ***
Documentation    API-Test-Design.md §10: bad tokens on every endpoint, unknown routes, versions,
...              methods, media types, paging, expiry, compression, CORS and the error envelope.
...
...              X-01, X-02 and X-08 are data-driven over the §8 inventory (``lib/runlist/inventory.py``):
...              templated tests run every row and report every failing one.

Resource         runlist.resource

Name             X Cross-cutting rules


*** Test Cases ***
X-01 Bad tokens on every protected endpoint
    [Documentation]    U2 (not a JWT) and U3 (a bad signature) on each endpoint whose auth isn't ``–``.
    [Template]    The endpoint refuses the token
    FOR    ${endpoint}    IN    @{PROTECTED_ENDPOINTS}
        ${endpoint}    a bad token
        ${endpoint}    a tampered token
    END

X-02 A bad token on every public endpoint
    [Documentation]    Q-T-08, closed: a token that is sent is always checked.
    [Template]    The endpoint refuses the token
    FOR    ${endpoint}    IN    @{PUBLIC_ENDPOINTS}
        ${endpoint}    a bad token
    END

X-03 An unknown endpoint
    [Tags]    known-issue    F-04
    When anon sends GET /nothing-here
    Then the API answers 404 not_found

X-03b An unknown endpoint, with a token
    When the stranger sends GET /nothing-here
    Then the API answers 404 not_found

X-04 API versions
    [Documentation]    GEN-02: an unknown version is refused; ``1`` and ``1.0`` mean ``v1``.
    When anon sends GET /api/v2/artists
    Then the API answers 400 bad_request
    When anon sends GET /api/1/artists
    Then the API answers 200
    When anon sends GET /api/1.0/artists
    Then the API answers 200

X-05 A wrong method
    [Tags]    known-issue    F-04
    When anon sends PUT /artists
    Then the API answers 405 method_not_allowed

X-05b A wrong method, with a token
    When the stranger sends PUT /artists
    Then the API answers 405 method_not_allowed

X-06 A wrong media type
    When the stranger sends POST /playlists    data=name=x    content_type=text/plain
    Then the API answers 415 unsupported_media_type

X-07 An unacceptable response type
    When anon sends GET /artists    Accept=application/xml
    Then the API answers 406

X-08 Paging rules on every paged list
    [Documentation]    Defaults 20 and 0; ``limit=100`` accepted; 0, 101 and ``offset=-1`` refused.
    [Template]    The paging rules hold on
    FOR    ${list}    IN    @{PAGED_LISTS}
        ${list}
    END

X-08b A limit of the wrong type on every paged list
    [Documentation]    API-Design.md (Pagination): ``?limit=abc`` answers ``400``.
    [Tags]    known-issue    F-03
    [Template]    A limit of the wrong type is a bad request on
    FOR    ${list}    IN    @{PAGED_LISTS}
        ${list}
    END

X-09 An expired access token
    [Documentation]    Needs the API and the suite to run with the same short ``APP_JWT_ACCESS_TOKEN_TTL``.
    [Tags]    p3
    Skip If    not $ACCESS_TOKEN_TTL    X-09 needs APP_JWT_ACCESS_TOKEN_TTL (e.g. 1m) set for the API and the suite
    Given a fresh user
    VAR    ${token}    ${FRESH.token}
    Sleep    ${ACCESS_TOKEN_TTL} 5s
    When ${token} sends GET /me
    Then the API answers 401 invalid_token

X-10 Compression
    [Documentation]    GEN-15.
    [Tags]    p3
    When anon sends GET /artists?limit=100    Accept-Encoding=gzip
    Then the API answers 200
    And the header Content-Encoding is gzip

X-11 CORS: the UI's origin is allowed
    [Documentation]    SEC-02.
    [Tags]    p3
    When anon sends OPTIONS /playlists
    ...    Origin=http://localhost:5173
    ...    Access-Control-Request-Method=POST
    ...    Access-Control-Request-Headers=authorization,content-type,if-match
    Then the API answers 200
    And the header Access-Control-Allow-Origin is http://localhost:5173
    And the header Access-Control-Allow-Headers contains if-match

X-11b CORS: another origin gets no Access-Control-Allow-Origin, and an error envelope
    [Tags]    p3    known-issue    F-05
    When anon sends OPTIONS /playlists    Origin=https://evil.example    Access-Control-Request-Method=POST
    Then the header Access-Control-Allow-Origin is absent

X-12 The error envelope on every kind of error
    [Documentation]    Also checked on every response by the client (``lib/runlist/contract.py``).
    When anon sends GET /me
    Then the API answers 401
    And the body matches the error schema
    When anon sends POST /auth/login    json={}
    Then the API answers 422
    And the body matches the error schema
    When anon sends GET /artists/${MISSING}
    Then the API answers 404
    And the body matches the error schema
    When anon sends GET /playlists/abc
    Then the API answers 400
    And the body matches the error schema
    When the stranger sends PUT /artists
    Then the API answers 405
    And the body matches the error schema


*** Keywords ***
The endpoint refuses the token
    [Arguments]    ${endpoint}    ${token}
    When ${token} sends ${endpoint.method} ${endpoint.path}
    Then the API answers 401 invalid_token
    And the header WWW-Authenticate contains invalid_token

The paging rules hold on
    [Arguments]    ${list}
    When ${list.caller} sends GET ${list.path}
    Then the API answers 200
    And the page echoes limit 20 and offset 0
    ${path}    With Query    ${list.path}    limit=100
    When ${list.caller} sends GET ${path}
    Then the API answers 200
    And the page echoes limit 100 and offset 0
    FOR    ${query}    IN    limit\=0    limit\=101    offset\=-1
        ${path}    With Query    ${list.path}    ${query}
        When ${list.caller} sends GET ${path}
        Then the API answers 422 validation_failed
    END

A limit of the wrong type is a bad request on
    [Arguments]    ${list}
    ${path}    With Query    ${list.path}    limit=abc
    When ${list.caller} sends GET ${path}
    Then the API answers 400 bad_request
