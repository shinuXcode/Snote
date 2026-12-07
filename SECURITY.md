# Security Policy

## Supported versions

Security fixes are prioritized for the latest published Snotee release and the current default branch. Older builds may not receive fixes.

## Reporting a vulnerability

Please use GitHub's **Report a vulnerability** action in the repository Security tab when private vulnerability reporting is available. Do not publish exploitable details in a public issue or discussion.

Include:
- Affected Snotee version, platform and device class.
- A concise impact description and reproduction steps.
- A minimal proof of concept where safe.
- Any relevant sanitized logs.

Do not send real notebook contents, personal documents, passwords, provider app passwords, access tokens or private keys.

## Scope and expectations

- Do not access, modify or delete another person's data.
- Do not perform denial-of-service testing against public services.
- Do not test against cloud accounts or infrastructure you do not own or have permission to assess.
- The project will acknowledge valid reports and work toward a fix, but no response-time guarantee or bug bounty is currently offered.

## Security limitations

Snotee is open source, but that does not mean it has undergone an independent security audit. BYOC encryption protects notebook archive contents before upload; it does not hide all provider-visible metadata such as file names, approximate sizes, account identity or access timing.
