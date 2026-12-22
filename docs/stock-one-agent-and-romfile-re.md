# Stock `one_agent` & `romfile` Static Observations (Sanitized)

> [!NOTE]
> **Scope:** Static string/header observations extracted from stock VNPT GW040-NS firmware (`ELF32 ARM` userland + `mtd1` `romfile` header). Contains **no** proprietary binaries, certificates, personal identifiers, or raw flash dumps.

## 1. `mtd1` (`romfile`) Format on Flash vs CWMP

- **On-flash `mtd1` (`romfile`, 256 KiB):** Begins with standard gzip magic (`1f8b0800...`), storing compressed XML configuration directly on flash.
- **CWMP-exported `ctromfile.cfg`:** Static strings in `userfs/bin/tr69` (`%s aes encrypt romfile failed`, `/tmp/cwmp_upload_ctromfile.cfg`, `/tmp/ct_store_romfile.conf`) indicate AES wrapping is applied when transferring `ctromfile.cfg` over CWMP rather than on raw `mtd1`.

## 2. Stock `userfs/bin/one_agent` (`ELF32 ARM`, `187,448` bytes)

- **Role:** VNPT OneLink / EasyMesh orchestration agent (`/onelinkagent/files/`, `/var/run/one_agent.pid`, `/var/run/comm_ctrl_socket_server`).
- **Transport:** Uses HTTPS/mTLS with `/etc/https/one_cert.crt`, `/etc/https/one_key.key`, and `/etc/https/instruction_agent.json`.
- **Mesh & Subprocesses:** Coordinates IEEE 1905.1 (`mac1905`, `/tmp/mesh_com_%d`) and helper daemons (`/userfs/bin/vnptt_apac`, `/userfs/bin/vnptt_simple_fileserver`, `/userfs/bin/vnptt_tbas`).
- **Privileged Hooks:** Exposes firmware loading (`agent_inst_load_firm`) and Proline mutation (`/usr/bin/prolinecmd xponpwd set %s`).
- **OpenWrt Replacement:** `prplmesh` + `usteer` replace this functionality cleanly in open source without vendor certificates or Proline mutation hooks.
