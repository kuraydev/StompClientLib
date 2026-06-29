//
//  StompClientLibExampleTests.swift
//  StompClientLibExampleTests
//
//  STOMP wire-format unit tests for StompClientLib. These exercise the pure
//  frame encode/decode/ack helpers that back the public client, without
//  needing a live WebSocket connection.
//

import XCTest
import StompClientLib

class StompClientLibExampleTests: XCTestCase {

    private let NUL = "\u{00}"

    // MARK: encode

    func testEncodeCommandHeadersAndBody() {
        let frame = StompFrame.encode(command: "SEND",
                                      headers: ["destination": "/app/hello"],
                                      body: "hi")
        XCTAssertTrue(frame.hasPrefix("SEND\n"))
        XCTAssertTrue(frame.contains("destination:/app/hello\n"))
        XCTAssertTrue(frame.contains("\nhi"))
        XCTAssertTrue(frame.hasSuffix(NUL))
    }

    func testEncodeNilBodyStillAddsBlankLineAndTerminator() {
        let frame = StompFrame.encode(command: "DISCONNECT", headers: ["id": "1"], body: nil)
        XCTAssertEqual(frame, "DISCONNECT\nid:1\n\n" + NUL)
    }

    func testEncodeNilCommandOmitsCommandLine() {
        let frame = StompFrame.encode(command: nil, headers: nil, body: nil)
        XCTAssertEqual(frame, "\n" + NUL)
    }

    // MARK: decode

    func testDecodeBasicFrame() {
        let raw = "MESSAGE\ndestination:/topic/x\nmessage-id:42\n\nhello world" + NUL
        let frame = StompFrame.decode(raw)
        XCTAssertEqual(frame?.command, "MESSAGE")
        XCTAssertEqual(frame?.headers["destination"], "/topic/x")
        XCTAssertEqual(frame?.headers["message-id"], "42")
        XCTAssertEqual(frame?.body, "hello world")
    }

    func testDecodeStripsLeadingEmptyLine() {
        let raw = "\nCONNECTED\nsession:abc\n\n" + NUL
        XCTAssertEqual(StompFrame.decode(raw)?.command, "CONNECTED")
        XCTAssertEqual(StompFrame.decode(raw)?.headers["session"], "abc")
    }

    // Regression: header values that contain ':' must be preserved (PR #56).
    func testDecodeKeepsColonInHeaderValue() {
        let raw = "MESSAGE\nlocation:ws://example.com:8080/path\n\nbody" + NUL
        let frame = StompFrame.decode(raw)
        XCTAssertEqual(frame?.headers["location"], "ws://example.com:8080/path")
    }

    func testDecodeStripsTrailingNullFromBody() {
        let raw = "MESSAGE\n\npayload" + NUL
        XCTAssertEqual(StompFrame.decode(raw)?.body, "payload")
        XCTAssertFalse(StompFrame.decode(raw)?.body.contains(NUL) ?? true)
    }

    func testDecodeEmptyStringReturnsNil() {
        XCTAssertNil(StompFrame.decode(""))
    }

    func testDecodePingFrameHasEmptyCommand() {
        // A server heart-beat is a lone newline; decode yields an empty command,
        // which the client treats as a pong.
        XCTAssertEqual(StompFrame.decode("\n")?.command, "")
    }

    // MARK: round trip

    func testEncodeDecodeRoundTrip() {
        let headers = ["destination": "/queue/a", "content-type": "text/plain"]
        let encoded = StompFrame.encode(command: "SEND", headers: headers, body: "payload")
        let decoded = StompFrame.decode(encoded)
        XCTAssertEqual(decoded?.command, "SEND")
        XCTAssertEqual(decoded?.headers["destination"], "/queue/a")
        XCTAssertEqual(decoded?.headers["content-type"], "text/plain")
        XCTAssertEqual(decoded?.body, "payload")
    }

    // MARK: ack mode mapping

    func testAckHeaderValueMapping() {
        XCTAssertEqual(StompFrame.ackHeaderValue(for: .AutoMode), "auto")
        XCTAssertEqual(StompFrame.ackHeaderValue(for: .ClientMode), "client")
        XCTAssertEqual(StompFrame.ackHeaderValue(for: .ClientIndividualMode), "client-individual")
    }

    // MARK: client defaults

    func testLoggingDisabledByDefault() {
        XCTAssertFalse(StompClientLib.isLoggingEnabled)
    }

    func testFreshClientIsNotConnected() {
        XCTAssertFalse(StompClientLib().isConnected())
    }
}
