# NetConnect

NetConnect is a Java 21 JavaFX LAN communication system with TLS/TCP control, authenticated sessions, group/private chat, UDP presence components, and NIO file transfer.

## Current implementation

The current `development` branch contains:

- Maven modules: `common`, `server`, and `client`.
- TLS 1.3 control transport on port `5050`; TLS 1.2 requires explicit opt-in.
- Shared-code authentication with case-insensitive active display-name protection.
- Bounded server session workers and lifecycle cleanup.
- Group and private chat routing with roster delivery.
- UDP presence encoder/service and client liveness components.
- NIO file transfer on port `5052`, transfer tickets, path sanitization, progress UI, and SHA-256 verification.
- JavaFX login, chat, online-users, and file-transfer views.

The production bootstrap currently starts the TLS control listener and NIO file-transfer service. The UDP presence service exists in its owned module but is not started by the production bootstrap yet. File bytes on the NIO channel are plaintext in v1; TLS protects the control channel only.

## Requirements

- Java 21
- Maven 3.9+
- Windows JavaFX runtime dependencies are resolved by Maven.

## Build and test

From PowerShell at `D:\netconnect`:

```powershell
mvn -B clean verify
```

This builds all modules and runs the common, server, and JavaFX client tests.

## Server setup and launch

The server requires a PKCS12 keystore and a non-empty shared access code. Do not commit either credential or keystore.

Set these values in the server PowerShell session:

```powershell
$env:NETCONNECT_ACCESS_CODE = '<local-access-code>'
$env:NETCONNECT_KEY_STORE = 'C:\path\to\server.p12'
$env:NETCONNECT_KEY_STORE_PASSWORD = '<keystore-password>'
```

Build/install the reactor artifacts locally, then launch through Maven. The Exec plugin uses the server module's complete runtime dependency graph, including `common` and Jackson:

```powershell
mvn -B -pl server -am install -DskipTests
mvn -f server\pom.xml org.codehaus.mojo:exec-maven-plugin:3.5.0:java
```

The server reports the TLS control port and remains running until Ctrl+C. Default ports are control `5050` and NIO transfer `5052`.

## JavaFX client setup and launch

For a development certificate, configure the matching truststore and optional server host:

```powershell
$env:NETCONNECT_SERVER_HOST = 'localhost'
$env:NETCONNECT_TRUST_STORE = 'C:\path\to\trusted.p12'
$env:NETCONNECT_TRUST_STORE_PASSWORD = '<truststore-password>'
```

Install the shared module, then launch the JavaFX application through the pinned JavaFX Maven plugin:

```powershell
mvn -B -pl common -am install -DskipTests
mvn -f client\pom.xml org.openjfx:javafx-maven-plugin:0.0.8:run
```

The client starts at the secure login screen. Enter the server host, display name, and the same access code used by the server. Network work runs outside the JavaFX Application Thread.

## Configuration

Non-secret defaults are documented in `.env.example`. Security-specific variables and local certificate setup are documented in [server security documentation](server/src/main/resources/com/netconnect/server/security/SECURITY.md). Never commit access codes, passwords, private keys, truststores, or machine-specific paths.

## Project structure

```text
common/  shared protocol, DTOs, configuration, and service contracts
server/  bootstrap, sessions, chat, discovery, security, and transfer services
client/  JavaFX shell, login, chat, discovery, and transfer views
docs/    protocol, architecture, evidence, and member notes
```

## Collaboration

`main` is stable, `development` is the integration branch, and feature work is submitted through pull requests. Shared contracts and ownership boundaries are documented in [docs/contracts/CONTRACT_DECISIONS.md](docs/contracts/CONTRACT_DECISIONS.md) and [docs/contracts/PROTOCOL.md](docs/contracts/PROTOCOL.md).
