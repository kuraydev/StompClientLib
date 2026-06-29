# StompClientLib

<p align="center">
<img width="200" height="200" src="Screenshots/socket.png">
</p>

<p align="center">
<a href="https://github.com/kuraydev/StompClientLib/blob/master/LICENSE">
<img src="https://img.shields.io/cocoapods/l/StompClientLib.svg" alt="License">
</a>
<a href="https://cocoapods.org/pods/StompClientLib">
<img src="https://img.shields.io/cocoapods/p/StompClientLib.svg" alt="Platform">
</a>
<a href="https://cocoapods.org/pods/StompClientLib">
<img src="https://img.shields.io/cocoapods/v/StompClientLib.svg" alt="Pod Version">
</a>
<a href="https://github.com/kuraydev/StompClientLib/actions/workflows/ci.yml">
<img src="https://github.com/kuraydev/StompClientLib/actions/workflows/ci.yml/badge.svg" alt="CI">
</a>
<a href="https://github.com/kuraydev/StompClientLib/issues">
<img src="https://img.shields.io/github/issues/kuraydev/StompClientLib.svg" alt="Issues">
</a>
<img src="https://img.shields.io/badge/Swift-5-orange.svg" alt="Swift 5">
</p>

<p align="center">
  <img alt="Swift STOMP Client Library" src="Screenshots/StompClientLib-Example.gif" width="500px" />
</p>

## Introduction

StompClientLib is a [STOMP](https://stomp.github.io/) (Simple Text Oriented
Messaging Protocol) client for iOS, written in Swift with Objective-C run-time
compatibility. It opens a WebSocket connection and layers STOMP 1.1 / 1.2
(connect, subscribe/unsubscribe, send, ack, transactions, receipts, ping,
auto-reconnect/disconnect) on top, surfaced through a delegate protocol.

The WebSocket transport is provided by Facebook's
[SocketRocket](https://github.com/facebookincubator/SocketRocket), which is
pulled in automatically as a dependency.

> **Note:** SocketRocket is in maintenance mode. A migration to Apple's
> first-party `URLSessionWebSocketTask` / `NWProtocolWebSocket` (which would also
> unblock Swift Package Manager support — see issue
> [#128](https://github.com/kuraydev/StompClientLib/issues/128)) is planned for a
> future major release.

## Supported STOMP versions

- **1.1**
- **1.2**
- 1.0 is not supported (never tested)

The client automatically negotiates `accept-version: 1.1,1.2` on connect, which
is what brokers such as Spring Boot expect.

## Requirements

| | Minimum |
|---|---|
| iOS deployment target | 12.0+ |
| Swift | 5.0+ |
| Xcode | 14+ (built & tested on Xcode 16 / 26) |

## Installation

### CocoaPods

StompClientLib is available through [CocoaPods](https://cocoapods.org). Add the
following line to your `Podfile`:

```ruby
pod 'StompClientLib'
```

Then run `pod install`. This also pulls in the transitive `SocketRocket`
dependency.

### Carthage

```ogdl
github "kuraydev/StompClientLib"
```

### Swift Package Manager

SPM is **not yet supported** because the underlying SocketRocket dependency does
not ship a `Package.swift`. It is tracked in issue
[#128](https://github.com/kuraydev/StompClientLib/issues/128) and is gated on the
planned migration to `URLSessionWebSocketTask`.

## Usage

```swift
import StompClientLib
```

### Open a connection

```swift
var socketClient = StompClientLib()
let url = URL(string: "ws://your-broker-host/your-endpoint")!
let request = NSURLRequest(url: url)
socketClient.openSocketWithURLRequest(request: request, delegate: self)
```

For self-signed / untrusted TLS certificates (e.g. a local `wss://` dev broker),
set `certificateCheckEnabled = false` **before** opening the socket. Leave it at
its default (`true`) in production so the system performs normal TLS validation:

```swift
socketClient.certificateCheckEnabled = false // accepts untrusted certs — dev only
```

### Enable logging (optional)

Diagnostics are silent by default. Turn them on while debugging:

```swift
StompClientLib.isLoggingEnabled = true
```

## StompClientLibDelegate

Conform to `StompClientLibDelegate` to receive connection and message events:

| Method | Called when |
|---|---|
| `stompClientDidConnect(client:)` | The STOMP `CONNECTED` frame is received |
| `stompClientDidDisconnect(client:)` | The socket disconnects or is closed |
| `stompClient(client:didReceiveMessageWithJSONBody:akaStringBody:withHeader:withDestination:)` | A `MESSAGE` frame arrives (body provided as parsed JSON **and** raw String) |
| `serverDidSendReceipt(client:withReceiptId:)` | A `RECEIPT` frame arrives |
| `serverDidSendError(client:withErrorMessage:detailedErrorMessage:)` | An `ERROR` frame or a transport failure occurs |
| `serverDidSendPing()` | The server sends a heart-beat / ping |

```swift
func stompClientDidConnect(client: StompClientLib!) {
    print("Socket connected")
    socketClient.subscribe(destination: "/topic/greetings")
}

func stompClientDidDisconnect(client: StompClientLib!) {
    print("Socket disconnected")
}

func stompClient(client: StompClientLib!,
                 didReceiveMessageWithJSONBody jsonBody: AnyObject?,
                 akaStringBody stringBody: String?,
                 withHeader header: [String: String]?,
                 withDestination destination: String) {
    print("Destination: \(destination)")
    print("JSON Body: \(String(describing: jsonBody))")
    print("String Body: \(stringBody ?? "nil")")
}

func serverDidSendReceipt(client: StompClientLib!, withReceiptId receiptId: String) {
    print("Receipt: \(receiptId)")
}

func serverDidSendError(client: StompClientLib!,
                        withErrorMessage description: String,
                        detailedErrorMessage message: String?) {
    print("Error: \(description) — \(message ?? "")")
}

func serverDidSendPing() {
    print("Server ping")
}
```

## Public API reference

### Connection

| Method | Description |
|---|---|
| `openSocketWithURLRequest(request:delegate:connectionHeaders:)` | Open the WebSocket and connect |
| `disconnect()` | Send `DISCONNECT` and close the socket |
| `isConnected() -> Bool` | Current connection state |
| `reconnect(request:delegate:connectionHeaders:time:exponentialBackoff:)` | Auto-reconnect while down (see below) |
| `stopReconnect()` | Cancel auto-reconnect |
| `autoDisconnect(time:)` | Disconnect after `time` seconds |
| `var certificateCheckEnabled: Bool` | `false` accepts untrusted SSL certificates (default `true`) |
| `static var isLoggingEnabled: Bool` | Console logging toggle (default `false`) |

### Subscriptions

| Method | Description |
|---|---|
| `subscribe(destination:)` | Subscribe with auto ack mode |
| `subscribeToDestination(destination:ackMode:)` | Subscribe with an explicit `StompAckMode` |
| `subscribeWithHeader(destination:withHeader:)` | Subscribe with custom headers |
| `unsubscribe(destination:)` | Unsubscribe from a destination |

`StompAckMode` is one of `.AutoMode`, `.ClientMode`, `.ClientIndividualMode`.

### Messaging & transactions

| Method | Description |
|---|---|
| `sendMessage(message:toDestination:withHeaders:withReceipt:)` | Send a text message |
| `sendJSONForDict(dict:toDestination:)` | Serialize a dictionary to JSON and send it |
| `ack(messageId:)` / `ack(messageId:withSubscription:)` | Acknowledge a message |
| `begin(transactionId:)` | Begin a transaction |
| `commit(transactionId:)` | Commit a transaction |
| `abort(transactionId:)` | Abort a transaction |

### Wire-format helpers

The pure STOMP frame core is exposed via `StompFrame` for advanced use and
testing:

- `StompFrame.encode(command:headers:body:) -> String`
- `StompFrame.decode(_:) -> (command: String, headers: [String: String], body: String)?`
- `StompFrame.ackHeaderValue(for:) -> String`

## Auto reconnect

```swift
// Reconnect with exponential backoff starting at 1s (default), capped at 60s.
socketClient.reconnect(request: request, delegate: self)

// Or with a fixed 4s interval:
socketClient.reconnect(request: request, delegate: self, time: 4.0, exponentialBackoff: false)
```

When `exponentialBackoff` is `true` (the default), the wait between attempts
grows geometrically (1s, 2s, 4s, …) up to 60s and resets once the connection is
re-established. Call `stopReconnect()` to cancel.

## Auto disconnect

```swift
socketClient.autoDisconnect(time: 3) // disconnect after 3 seconds
```

## Login / passcode

The library connects anonymously by default. To send credentials, supply them as
connection headers when opening the socket:

```swift
let headers = ["login": "admin", "passcode": "password"]
socketClient.openSocketWithURLRequest(request: request, delegate: self, connectionHeaders: headers)
```

## Example app

`StompClientLibExample/` contains a UIKit demo. By default it points at a local
Spring Boot broker (`ws://localhost:8080`); change the URL in `ViewController.swift`
to target your own broker.

```bash
cd StompClientLibExample
pod install
open StompClientLibExample.xcworkspace
```

## Contributing

Contributions are welcome — please read [CONTRIBUTING.md](CONTRIBUTING.md) first.
Keep in mind that the public API and Objective-C compatibility are a contract for
existing consumers.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Author

Kuray Ogun (FreakyCoder) — kurayogun@gmail.com

## License

StompClientLib is available under the MIT license. See [LICENSE](LICENSE) for
more information.
