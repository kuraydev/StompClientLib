//
//  StompClientLib.swift
//  StompClientLib
//
//  Created by Kuray (FreakyCoder)
//  Created at July 07, 2017
//

import Foundation
import SocketRocket

// Fundamental Protocols
@objc
public protocol StompClientLibDelegate: AnyObject {
    func stompClient(client: StompClientLib!,
                     didReceiveMessageWithJSONBody jsonBody: AnyObject?,
                     akaStringBody stringBody: String?,
                     withHeader header: [String: String]?,
                     withDestination destination: String)

    func stompClientDidDisconnect(client: StompClientLib!)
    func stompClientDidConnect(client: StompClientLib!)
    func serverDidSendReceipt(client: StompClientLib!, withReceiptId receiptId: String)
    func serverDidSendError(client: StompClientLib!, withErrorMessage description: String, detailedErrorMessage message: String?)
    func serverDidSendPing()
}

@objcMembers
public class StompClientLib: NSObject, SRWebSocketDelegate {
    /// When `true`, the library prints diagnostic information to the console.
    /// Defaults to `false` so the library no longer pollutes consumer logs.
    public static var isLoggingEnabled = false

    /// Upper bound for the exponential reconnect interval, in seconds.
    private static let maxReconnectInterval: TimeInterval = 60

    var socket: SRWebSocket?
    var sessionId: String?
    weak var delegate: StompClientLibDelegate?
    var connectionHeaders: [String: String]?
    public var connection: Bool = false
    public var certificateCheckEnabled = true
    private var urlRequest: NSURLRequest?

    private var reconnectTimer: Timer?
    private var reconnectAttempts = 0

    private static func log(_ message: @autoclosure () -> String) {
        if isLoggingEnabled {
            print("StompClientLib: \(message())")
        }
    }

    public func sendJSONForDict(dict: AnyObject, toDestination destination: String) {
        do {
            let theJSONData = try JSONSerialization.data(withJSONObject: dict, options: JSONSerialization.WritingOptions())
            let theJSONText = String(data: theJSONData, encoding: String.Encoding.utf8)
            let header = [StompCommands.commandHeaderContentType: "application/json;charset=UTF-8"]
            sendMessage(message: theJSONText!, toDestination: destination, withHeaders: header, withReceipt: nil)
        } catch {
            StompClientLib.log("error serializing JSON: \(error)")
        }
    }

    public func openSocketWithURLRequest(request: NSURLRequest, delegate: StompClientLibDelegate, connectionHeaders: [String: String]? = nil) {
        self.connectionHeaders = connectionHeaders
        self.delegate = delegate
        self.urlRequest = request
        // Opening the socket
        openSocket()
        self.connection = true
    }

    private func openSocket() {
        if socket == nil || socket?.readyState == .CLOSED {
            if certificateCheckEnabled == true {
                self.socket = SRWebSocket(urlRequest: urlRequest! as URLRequest)
            } else {
                self.socket = SRWebSocket(urlRequest: urlRequest! as URLRequest, protocols: [], allowsUntrustedSSLCertificates: true)
            }

            socket!.delegate = self
            socket!.open()
        }
    }

    private func closeSocket() {
        if let delegate = delegate {
            DispatchQueue.main.async(execute: {
                delegate.stompClientDidDisconnect(client: self)
                if self.socket != nil {
                    // Close the socket
                    self.socket!.close()
                    self.socket!.delegate = nil
                    self.socket = nil
                }
            })
        }
    }

    /*
     Main Connection Method to open socket
     */
    private func connect() {
        if socket?.readyState == .OPEN {
            // Support for Spring Boot 2.1.x
            if connectionHeaders == nil {
                connectionHeaders = [StompCommands.commandHeaderAcceptVersion: "1.1,1.2"]
            } else {
                connectionHeaders?[StompCommands.commandHeaderAcceptVersion] = "1.1,1.2"
            }
            // at the moment only anonymous logins
            self.sendFrame(command: StompCommands.commandConnect, header: connectionHeaders, body: nil)
        } else {
            self.openSocket()
        }
    }

    public func webSocket(_ webSocket: SRWebSocket!, didReceiveMessage message: Any!) {
        func handle(string: String) {
            if let frame = StompFrame.decode(string) {
                receiveFrame(command: frame.command, headers: frame.headers, body: frame.body)
            }
        }

        if let strData = message as? NSData {
            if let msg = String(data: strData as Data, encoding: String.Encoding.utf8) {
                handle(string: msg)
            }
        } else if let str = message as? String {
            handle(string: str)
        }
    }

    public func webSocketDidOpen(_ webSocket: SRWebSocket!) {
        StompClientLib.log("WebSocket is connected")
        connect()
    }

    public func webSocket(_ webSocket: SRWebSocket!, didFailWithError error: Error!) {
        StompClientLib.log("didFailWithError: \(String(describing: error))")
        // The socket failed, so we are no longer connected. Without this the
        // auto-reconnect timer (which only fires while !isConnected) never runs.
        connection = false

        if let delegate = delegate {
            let nsError = error as NSError?
            DispatchQueue.main.async(execute: {
                delegate.serverDidSendError(client: self,
                                            withErrorMessage: error.localizedDescription,
                                            detailedErrorMessage: nsError?.debugDescription)
            })
        }
    }

    public func webSocket(_ webSocket: SRWebSocket!, didCloseWithCode code: Int, reason: String!, wasClean: Bool) {
        StompClientLib.log("didCloseWithCode \(code), reason: \(String(describing: reason))")
        // A server-initiated close means we are no longer connected (issue #123).
        connection = false
        if let delegate = delegate {
            DispatchQueue.main.async(execute: {
                delegate.stompClientDidDisconnect(client: self)
            })
        }
    }

    public func webSocket(_ webSocket: SRWebSocket!, didReceivePong pongPayload: Data!) {
        StompClientLib.log("didReceivePong")
    }

    private func sendFrame(command: String?, header: [String: String]?, body: AnyObject?) {
        if socket?.readyState == .OPEN {
            let frameString = StompFrame.encode(command: command, headers: header, body: body as? String)

            if socket?.readyState == .OPEN {
                socket?.send(frameString)
            } else {
                if let delegate = delegate {
                    DispatchQueue.main.async(execute: {
                        delegate.stompClientDidDisconnect(client: self)
                    })
                }
            }
        }
    }

    private func destinationFromHeader(header: [String: String]) -> String {
        return header[StompCommands.commandHeaderDestination] ?? ""
    }

    private func dictForJSONString(jsonStr: String?) -> AnyObject? {
        if let jsonStr = jsonStr {
            do {
                if let data = jsonStr.data(using: String.Encoding.utf8) {
                    let json = try JSONSerialization.jsonObject(with: data, options: .allowFragments)
                    return json as AnyObject
                }
            } catch {
                StompClientLib.log("error serializing JSON: \(error)")
            }
        }
        return nil
    }

    private func receiveFrame(command: String, headers: [String: String], body: String?) {
        if command == StompCommands.responseFrameConnected {
            // Connected
            if let sessId = headers[StompCommands.responseHeaderSession] {
                sessionId = sessId
            }

            if let delegate = delegate {
                DispatchQueue.main.async(execute: {
                    delegate.stompClientDidConnect(client: self)
                })
            }
        } else if command == StompCommands.responseFrameMessage {   // Message comes to this part
            // Response
            if let delegate = delegate {
                DispatchQueue.main.async(execute: {
                    delegate.stompClient(client: self,
                                         didReceiveMessageWithJSONBody: self.dictForJSONString(jsonStr: body),
                                         akaStringBody: body,
                                         withHeader: headers,
                                         withDestination: self.destinationFromHeader(header: headers))
                })
            }
        } else if command == StompCommands.responseFrameReceipt {   //
            // Receipt
            if let delegate = delegate {
                if let receiptId = headers[StompCommands.responseHeaderReceiptId] {
                    DispatchQueue.main.async(execute: {
                        delegate.serverDidSendReceipt(client: self, withReceiptId: receiptId)
                    })
                }
            }
        } else if command.isEmpty {
            // Pong from the server
            socket?.send(StompCommands.commandPing)
            if let delegate = delegate {
                DispatchQueue.main.async(execute: {
                    delegate.serverDidSendPing()
                })
            }
        } else if command == StompCommands.responseFrameError {
            // Error
            if let delegate = delegate {
                if let msg = headers[StompCommands.responseHeaderErrorMessage] {
                    DispatchQueue.main.async(execute: {
                        delegate.serverDidSendError(client: self, withErrorMessage: msg, detailedErrorMessage: body)
                    })
                }
            }
        }
    }

    public func sendMessage(message: String, toDestination destination: String, withHeaders headers: [String: String]?, withReceipt receipt: String?) {
        var headersToSend = [String: String]()
        if let headers = headers {
            headersToSend = headers
        }

        // Setting up the receipt.
        if let receipt = receipt {
            headersToSend[StompCommands.commandHeaderReceipt] = receipt
        }

        headersToSend[StompCommands.commandHeaderDestination] = destination

        // Setting up the content length.
        let contentLength = message.utf8.count
        headersToSend[StompCommands.commandHeaderContentLength] = "\(contentLength)"

        // Setting up content type as plain text.
        if headersToSend[StompCommands.commandHeaderContentType] == nil {
            headersToSend[StompCommands.commandHeaderContentType] = "text/plain"
        }
        sendFrame(command: StompCommands.commandSend, header: headersToSend, body: message as AnyObject)
    }

    /*
     Main Connection Check Method
     */
    public func isConnected() -> Bool {
        return connection
    }

    /*
     Main Subscribe Method with topic name
     */
    public func subscribe(destination: String) {
        connection = true
        subscribeToDestination(destination: destination, ackMode: .AutoMode)
    }

    public func subscribeToDestination(destination: String, ackMode: StompAckMode) {
        let ack = StompFrame.ackHeaderValue(for: ackMode)
        var headers = [StompCommands.commandHeaderDestination: destination, StompCommands.commandHeaderAck: ack, StompCommands.commandHeaderDestinationId: ""]
        if destination != "" {
            headers = [StompCommands.commandHeaderDestination: destination, StompCommands.commandHeaderAck: ack, StompCommands.commandHeaderDestinationId: destination]
        }
        self.sendFrame(command: StompCommands.commandSubscribe, header: headers, body: nil)
    }

    public func subscribeWithHeader(destination: String, withHeader header: [String: String]) {
        var headerToSend = header
        headerToSend[StompCommands.commandHeaderDestination] = destination
        sendFrame(command: StompCommands.commandSubscribe, header: headerToSend, body: nil)
    }

    /*
     Main Unsubscribe Method with topic name
     */
    public func unsubscribe(destination: String) {
        connection = false
        var headerToSend = [String: String]()
        headerToSend[StompCommands.commandHeaderDestinationId] = destination
        sendFrame(command: StompCommands.commandUnsubscribe, header: headerToSend, body: nil)
    }

    public func begin(transactionId: String) {
        var headerToSend = [String: String]()
        headerToSend[StompCommands.commandHeaderTransaction] = transactionId
        sendFrame(command: StompCommands.commandBegin, header: headerToSend, body: nil)
    }

    public func commit(transactionId: String) {
        var headerToSend = [String: String]()
        headerToSend[StompCommands.commandHeaderTransaction] = transactionId
        sendFrame(command: StompCommands.commandCommit, header: headerToSend, body: nil)
    }

    public func abort(transactionId: String) {
        var headerToSend = [String: String]()
        headerToSend[StompCommands.commandHeaderTransaction] = transactionId
        sendFrame(command: StompCommands.commandAbort, header: headerToSend, body: nil)
    }

    public func ack(messageId: String) {
        var headerToSend = [String: String]()
        headerToSend[StompCommands.commandHeaderMessageId] = messageId
        sendFrame(command: StompCommands.commandAck, header: headerToSend, body: nil)
    }

    public func ack(messageId: String, withSubscription subscription: String) {
        var headerToSend = [String: String]()
        headerToSend[StompCommands.commandHeaderMessageId] = messageId
        headerToSend[StompCommands.commandHeaderSubscription] = subscription
        sendFrame(command: StompCommands.commandAck, header: headerToSend, body: nil)
    }

    /*
     Main Disconnection Method to close the socket
     */
    public func disconnect() {
        connection = false
        var headerToSend = [String: String]()
        headerToSend[StompCommands.commandDisconnect] = String(Int(Date().timeIntervalSince1970))
        sendFrame(command: StompCommands.commandDisconnect, header: headerToSend, body: nil)
        // Close the socket to allow recreation
        self.closeSocket()
    }

    /// Auto reconnect after the given interval while the connection is down.
    ///
    /// When `exponentialBackoff` is `true` (the default) the wait between
    /// attempts grows geometrically from `time` (1s, 2s, 4s, …) up to a 60s
    /// cap and resets once a connection is re-established. Pass `false` to keep
    /// the legacy fixed-interval behaviour. Call `stopReconnect()` to cancel.
    public func reconnect(request: NSURLRequest, delegate: StompClientLibDelegate, connectionHeaders: [String: String] = [String: String](), time: Double = 1.0, exponentialBackoff: Bool = true) {
        reconnectAttempts = 0
        scheduleReconnect(request: request, delegate: delegate, connectionHeaders: connectionHeaders, time: time, exponentialBackoff: exponentialBackoff)
    }

    private func scheduleReconnect(request: NSURLRequest, delegate: StompClientLibDelegate, connectionHeaders: [String: String], time: Double, exponentialBackoff: Bool) {
        reconnectTimer?.invalidate()
        let interval: TimeInterval = exponentialBackoff
            ? min(time * pow(2.0, Double(reconnectAttempts)), StompClientLib.maxReconnectInterval)
            : time
        reconnectTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            if self.isConnected() {
                self.reconnectAttempts = 0
            } else {
                self.reconnectAttempts += 1
                self.reconnectLogic(request: request, delegate: delegate, connectionHeaders: connectionHeaders)
            }
            self.scheduleReconnect(request: request, delegate: delegate, connectionHeaders: connectionHeaders, time: time, exponentialBackoff: exponentialBackoff)
        }
    }

    private func reconnectLogic(request: NSURLRequest, delegate: StompClientLibDelegate, connectionHeaders: [String: String] = [String: String]()) {
        // Check if connection is alive or dead
        guard !self.isConnected() else { return }
        if checkConnectionHeader(connectionHeaders: connectionHeaders) {
            openSocketWithURLRequest(request: request, delegate: delegate, connectionHeaders: connectionHeaders)
        } else {
            openSocketWithURLRequest(request: request, delegate: delegate)
        }
    }

    public func stopReconnect() {
        reconnectTimer?.invalidate()
        reconnectTimer = nil
        reconnectAttempts = 0
    }

    private func checkConnectionHeader(connectionHeaders: [String: String] = [String: String]()) -> Bool {
        if connectionHeaders.isEmpty {
            // No connection header
            return false
        } else {
            // There is a connection header
            return true
        }
    }

    // Autodisconnect with a given time
    public func autoDisconnect(time: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + time) {
            // Disconnect the socket
            self.disconnect()
        }
    }
}
