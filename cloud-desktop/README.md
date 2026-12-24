# Cloud desktop (Oracle Cloud, free)

A Linux computer in the cloud with a desktop, files, Firefox and Docker. You open it in your browser, and it keeps running when your laptop is off. It isn't part of the game yet.

## 1. Make the account

1. Sign up at <https://www.oracle.com/cloud/free/>. It asks for a card to check who you are, and may put a temporary hold on it. Prepaid cards are refused.
2. Choose the **home region** closest to you. The free machine can only be made there, so treat the choice as permanent.
3. Stay on the free account. Don't press **Upgrade** to Pay As You Go: that is what lets Oracle charge the card.

## 2. Make the machine

In the console: **Compute → Instances → Create instance**.

| Setting | Choose |
|---|---|
| Image | Canonical Ubuntu 24.04 (not "Minimal") |
| Shape | Ampere → `VM.Standard.A1.Flex`, 2 OCPUs, 12 GB memory |
| Networking | A new network with a public subnet, and a public IPv4 address |
| SSH keys | Generate a key pair and **download the private key** (you can't get it again later) |
| Boot volume | 100 GB (200 GB is free in total) |
| Advanced options → Management → cloud-init script | Paste all of [`setup.sh`](setup.sh) |

Check that the shape says "Always Free-eligible" before you press **Create**. "Out of capacity" means the free machines are taken in that region: try another availability domain, or again later.

Copy the machine's public IP address when it appears. Don't open any extra ports: SSH is all this needs.

## 3. Open the desktop

In PowerShell on your laptop, with your key file and IP address filled in. This waits for the setup to finish, then shows the result and your desktop password:

```bash
ssh -i "$HOME\Downloads\ssh-key.key" ubuntu@YOUR_IP "cloud-init status --wait; sudo tail -n 1 /var/log/cloud-desktop.log; cat ~/.cloud-desktop/password.txt"
```

Then open the connection, and leave that window open while you use the desktop:

```bash
ssh -i "$HOME\Downloads\ssh-key.key" -N -L 6080:127.0.0.1:6080 ubuntu@YOUR_IP
```

Go to <http://localhost:6080/vnc.html?autoconnect=true&resize=remote> and type the password.

Closing the window only disconnects you. Whatever is running on the desktop carries on.

## Good to know

- **Idle machines:** Oracle can take back a free machine when, over 7 days, its processor, network and memory use are all under 20%. Keep copies of anything you'd miss.
- **Docker images** need an ARM (`arm64`) version. Most popular ones have it.
- **Start again:** terminate the instance (tick the box that deletes the boot volume too), then repeat step 2.
- **It's for trying things,** so don't sign in to your main accounts on it. Anyone with your key file can get in: never share it or commit it.
- **No sound,** and video is choppy: this is a remote picture of the screen.
