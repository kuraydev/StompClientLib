//
//  StompFrame.swift
//  StompClientLib
//
//  Pure, transport-agnostic STOMP frame encoding/decoding helpers.
//  Depends only on Foundation, so it stays unit-testable without a live
//  WebSocket and without UIKit.
//

import Foundation

struct StompCommands {
    // Basic Commands
    static let commandConnect = "CONNECT"
    static let commandSend = "SEND"
    static let commandSubscribe = "SUBSCRIBE"
    static let commandUnsubscribe = "UNSUBSCRIBE"
    static let commandBegin = "BEGIN"
    static let commandCommit = "COMMIT"
    static let commandAbort = "ABORT"
    static let commandAck = "ACK"
    static let commandDisconnect = "DISCONNECT"
    static let commandPing = "\n"

    static let controlChar = String(format: "%C", arguments: [0x00])

    // Ack Mode
    static let ackClientIndividual = "client-individual"
    static let ackClient = "client"
    static let ackAuto = "auto"
    // Header Commands
    static let commandHeaderReceipt = "receipt"
    static let commandHeaderDestination = "destination"
    static let commandHeaderDestinationId = "id"
    static let commandHeaderContentLength = "content-length"
    static let commandHeaderContentType = "content-type"
    static let commandHeaderAck = "ack"
    static let commandHeaderTransaction = "transaction"
    static let commandHeaderMessageId = "id"
    static let commandHeaderSubscription = "subscription"
    static let commandHeaderDisconnected = "disconnected"
    static let commandHeaderHeartBeat = "heart-beat"
    static let commandHeaderAcceptVersion = "accept-version"
    // Header Response Keys
    static let responseHeaderSession = "session"
    static let responseHeaderReceiptId = "receipt-id"
    static let responseHeaderErrorMessage = "message"
    // Frame Response Keys
    static let responseFrameConnected = "CONNECTED"
    static let responseFrameMessage = "MESSAGE"
    static let responseFrameReceipt = "RECEIPT"
    static let responseFrameError = "ERROR"
}

public enum StompAckMode {
    case AutoMode
    case ClientMode
    case ClientIndividualMode
}

/// Pure helpers for building and parsing STOMP frames. Exposed publicly so the
/// wire format can be unit-tested (and reused) independently of the WebSocket
/// transport. The behaviour mirrors what `StompClientLib` sends/receives.
public enum StompFrame {

    /// Builds a STOMP frame string for the given command, headers and optional
    /// text body, terminated by the STOMP NULL control character.
    public static func encode(command: String?, headers: [String: String]?, body: String?) -> String {
        var frame = ""

        if let command = command {
            frame += command + "\n"
        }

        if let headers = headers {
            for (key, value) in headers {
                frame += key
                frame += ":"
                frame += value
                frame += "\n"
            }
        }

        if let body = body {
            frame += "\n"
            frame += body
        } else {
            frame += "\n"
        }

        frame += StompCommands.controlChar
        return frame
    }

    /// Parses a raw STOMP frame string into its command, headers and body.
    /// Header values that themselves contain ':' are preserved (e.g. URLs).
    /// Returns `nil` if no command line can be found.
    public static func decode(_ string: String) -> (command: String, headers: [String: String], body: String)? {
        var contents = string.components(separatedBy: "\n")
        if contents.first == "" {
            contents.removeFirst()
        }

        guard let command = contents.first else {
            return nil
        }

        var headers = [String: String]()
        var body = ""
        var hasHeaders = false

        contents.removeFirst()
        for line in contents {
            if hasHeaders == true {
                body += line
            } else {
                if line == "" {
                    hasHeaders = true
                } else {
                    let parts = line.components(separatedBy: ":")
                    if let key = parts.first {
                        headers[key] = parts.dropFirst().joined(separator: ":")
                    }
                }
            }
        }

        // Remove the trailing NULL control character from the body, if present.
        if body.hasSuffix("\0") {
            body = body.replacingOccurrences(of: "\0", with: "")
        }

        return (command, headers, body)
    }

    /// Maps a public `StompAckMode` to its STOMP `ack` header value.
    public static func ackHeaderValue(for mode: StompAckMode) -> String {
        switch mode {
        case .ClientMode:
            return StompCommands.ackClient
        case .ClientIndividualMode:
            return StompCommands.ackClientIndividual
        case .AutoMode:
            return StompCommands.ackAuto
        }
    }
}
