# NetConnect - Team Guide (read this first)

Repository: https://github.com/kavishanthn16-svg/netconnect.git
Branch to use: `main` (it contains everything merged from `development`)

---

## 1. What NetConnect is

NetConnect is a small chat and file-sharing program for people on the same Wi-Fi or classroom network.

- One PC runs the **server**.
- Every other PC runs the **client** (a JavaFX window) and connects to the server.

## 2. What you can do with it

1. **Log in** with the server address, a name (3-24 characters) and the shared access code.
   A wrong code is rejected. A name already in use is rejected.
2. **See who is online.** The list updates when people join or leave.
3. **Group chat** (everyone sees it) and **private chat** (only the chosen person sees it).
4. **UDP liveness indicator** - shows the server is still sending "I'm alive" signals.
5. **Send a file** (up to 20 MB) to one person. They accept or reject it. If they accept, you see a
   progress bar and a checksum (SHA-256) check that confirms the file arrived undamaged.

## 3. How it works (simple version)

The program uses three network connections to the server:

| Connection | Port | What it carries |
|---|---|---|
| Secure TCP (TLS) | 5050 | Login, chat, online list, file offers and accept/reject |
| UDP | 5051 | Small "I'm alive" signals (only for the liveness icon) |
| NIO TCP | 5052 | The actual file bytes (NOT encrypted in v1) |

**Sending a file:**
1. Alice offers a file to Bob over the secure connection (name, size, checksum).
2. Bob accepts. The server gives Alice and Bob each a one-time pass that expires in 60 seconds.
3. Both connect to port 5052 and show their pass.
4. Alice's file bytes go to the server, then on to Bob.
5. Bob checks the checksum. Both see a success message.

## 4. Who owns what

| Index | Topic | Folders |
|---|---|---|
| 234042R | TLS and login security | `server/security`, `client/security` |
| 234106T | Threads, sessions, app shell, shared code | `server/session`, `server/bootstrap`, `client/shell`, `common` |
| 234229X | TCP chat | `server/chat`, `client/chat` |
| 234012C | UDP presence | `server/discovery`, `client/discovery` |
| 234077D | NIO file transfer | `server/transfer`, `client/transfer` |

Rule: only change your own folders. Do not edit `common/`, the root `pom.xml`, ports or message
formats without agreeing with the team first (open a CONTRACT-CHANGE issue).

---

## 5. Step by step: get the latest version

### 5.1 Install the tools (once per PC)
1. Install **JDK 21** (Temurin 21 is fine).
2. Install **Maven 3.9 or newer** and add it to PATH.
3. Install **Git**.
4. Check in PowerShell:
   ```powershell
   java -version     # must show 21 (or newer)
   mvn -version      # must show Maven 3.9+ and Java 21
   git --version
   ```
   If `mvn -version` shows a Java version other than 21, set `JAVA_HOME` to your JDK 21 folder.

### 5.2 First time: clone the repo
```powershell
git clone https://github.com/kavishanthn16-svg/netconnect.git
cd netconnect
```

### 5.3 Already have the repo: pull the update
Commit or stash your own changes first, then:
```powershell
cd netconnect
git status                 # should be clean; if not, commit or stash
git checkout main
git pull origin main
```
If you work on a feature branch, bring the update into it:
```powershell
git checkout <your-feature-branch>
git merge origin/main      # fix conflicts ONLY in your own files; ask the owner for others
```
Never force-push `main` or `development`.

### 5.4 Check that everything builds (needs internet the first time)
```powershell
mvn -B clean verify
```
Expected result: `BUILD SUCCESS`. If it fails, send the error text to the team - do not edit
other people's folders to fix it.

---

## 6. Step by step: run the app

All launchers are in the `scripts` folder. Double-click them or run them from PowerShell.
Secrets are stored OUTSIDE the repo in `%LOCALAPPDATA%\NetConnect`.

### 6.1 On the SERVER PC (one person)
1. Double-click `scripts\start-server.bat`.
2. First run only: it builds the project and creates a certificate. This takes a few minutes.
3. When asked, type the **shared access code** (hidden while typing). Tell your team this code in
   person. Never put it in Git or a group chat that others can see.
4. The window prints:
   - `NetConnect TLS control listening on port 5050`
   - the IP addresses of this PC. Use the one for your **Wi-Fi or Ethernet** adapter
     (ignore virtual ones such as vEthernet or WSL).
   - the path of `server.cer`.
5. Leave the window open. Press Ctrl+C to stop the server.

### 6.2 Windows Firewall (server PC, for other PCs to connect)
Allow these ports for the private/classroom network (run PowerShell as Administrator):
```powershell
New-NetFirewallRule -DisplayName "NetConnect TCP" -Direction Inbound -Protocol TCP -LocalPort 5050,5052 -Action Allow -Profile Private
New-NetFirewallRule -DisplayName "NetConnect UDP" -Direction Inbound -Protocol UDP -LocalPort 5051 -Action Allow -Profile Private
```
Make sure the Wi-Fi network is set to "Private" in Windows.

### 6.3 On the SAME PC as the server (testing alone)
1. Double-click `scripts\start-client.bat`.
2. Press Enter at "Server host" (uses `localhost`). It trusts the server certificate automatically.
3. Log in with a name and the access code.
4. Run `start-client.bat` again for a second window and use a different name.

### 6.4 On OTHER PCs
1. Get `server.cer` from the server PC (USB stick, shared folder, etc.).
   It is in `%LOCALAPPDATA%\NetConnect\server.cer` on the server PC.
2. Double-click `scripts\start-client.bat`.
3. Server host: type the server PC's Wi-Fi IP (for example `192.168.1.20`).
4. First time only: give the path to `server.cer`.
5. Log in with a unique name and the access code.

### 6.5 Try each feature (about 2 minutes)
1. Log in with two or more users. Check the online list shows everyone.
2. **Chat tab:** send a group message, then a private message. A third user must NOT see the private one.
3. **Online users:** watch the liveness indicator. Stop the server briefly to see it go stale.
4. **File Transfers tab:** pick a user and a file, send the offer. On the other window, accept and
   choose where to save. Check the progress bar and the success message.
5. Edge cases: reject an offer; send a 0-byte file; send a file over 20 MB (must be refused);
   close the receiver mid-transfer.

---

## 7. Running only your own tests
```powershell
# Everything
mvn -B clean verify

# Example: file transfer tests only
mvn -B -pl server -am "-Dtest=NioFileServerIntegrationTest,NioHandshakeTest" "-Dsurefire.failIfNoSpecifiedTests=false" test
```

## 8. Troubleshooting

| Problem | Likely cause and fix |
|---|---|
| `mvn` or `java` not found | Install JDK 21 / Maven and reopen PowerShell. |
| Build fails, wrong Java | `mvn -version` must show Java 21. Fix `JAVA_HOME`. |
| `PKIX path building failed` | The client does not trust the server certificate. Get `server.cer` from the server PC and delete `%LOCALAPPDATA%\NetConnect\client-trusted.p12`, then run the client again. |
| Cannot connect from another PC | Wrong IP (using a virtual adapter), firewall rules missing, Wi-Fi set to Public, or PCs on different networks. |
| Certificate name mismatch | You connected by a name/IP not in the certificate. Delete the server's `%LOCALAPPDATA%\NetConnect\server.p12` and restart the server so it regenerates with current IPs; send the new `server.cer` to clients. |
| Chat works but file transfer fails ("Waiting for file data...") | The server must tell clients a reachable host for port 5052. `start-server.bat` now sets `NETCONNECT_SERVER_HOST` to the Wi-Fi IP automatically and prints `File-transfer host advertised to clients: <ip>`. If it says `localhost`, set it by hand before starting the server: `$env:NETCONNECT_SERVER_HOST = "<wifi-ip>"`. Also check the firewall allows TCP 5052. |
| Port already in use | An old server is still running. Close it (or end the `java` process) and try again. |
| Name already taken | Someone is logged in with that name. Use another or wait for them to disconnect. |
| Login rejected | Wrong access code. |

## 9. Known limitations (state these honestly in the demo and report)

- File bytes on port 5052 are NOT encrypted. Only the control channel (5050) uses TLS.
  Use trusted LAN and non-sensitive files.
- The certificate is self-signed for demo use; each PC must trust the server's `server.cer`.
- One chat room, no message history, files up to 20 MB, one transfer at a time per sender.
- Java 21 and Maven are required on every PC (no installer in v1).
- UDP presence is only a hint; the secure online list is always the source of truth.

## 10. Final steps for the team

1. Each member: run the app, check your own feature and prepare your 2-minute demo.
2. Everyone: run tests T01-T12 together, ideally with two real PCs (test T11).
3. Save screenshots and logs (no secrets) in `docs/evidence`.
4. Write your member notes in `docs/member-notes`.
5. One person builds the final ZIP (source + report PDF, without `.git`, `target`, keys or secrets)
   and submits it to Moodle before the extended deadline of **4 December 2026**.
