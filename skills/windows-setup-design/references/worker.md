# Implement an installer worker

Use the existing engine transaction or a small module in the project's native stack. Start with one operation and a fake system adapter, then wire it to the same entry point used by the wizard and silent CLI. Rust, C and other native implementations can call OS APIs directly without PowerShell.

## Define the trust boundary

The unprivileged bootstrapper presents choices and displays events. The worker authorizes the operation, derives its plan from trusted state, performs mutations and verifies the result. Stay per-user where possible. For machine changes use the engine's elevation mechanism or a narrowly scoped signed worker in protected storage. Never run a helper from a user-writable location. Follow [staging and signature rules](packaging.md) and reverify the protected copy before execution.

For a separate process, use an authenticated local channel such as a local-only named pipe with a restrictive ACL. Verify both peers against the intended identities and session, bind one fresh nonce to the launch and reject replay. Bound frame length, enforce protocol version and reject malformed, duplicate or unknown fields. Treat every caller choice as untrusted even after authentication. Never accept shell text, executable paths, arbitrary arguments or secrets over this interface.

## Freeze the inputs

- **Manifest** - verify the exact signed bytes against local trust policy before parsing. Pin product, generation, architecture, roles, relative file names, lengths, hashes and expected publishers. Enforce extraction limits and safe destinations. Keep the validated manifest immutable throughout the operation.
- **Request** - decode once into a closed operation type. Validate required and forbidden arguments, scope, role, destination policy and authorization. Resolve package IDs against verified media and installation IDs against protected records. Bind the frozen plan to the manifest digest and transaction ID.

```text
Operation = Fresh(packageId, scope, role, destinationChoice)
          | Update(installId, packageId) | Repair(installId)
          | Uninstall(installId, keepData = true) | Resume(transactionId)
Event     = (transactionId, sequence, phase, bytesDone, bytesTotal?, canCancel, code?)
Result    = (transactionId, outcome, phase, code, nextAction)
```

Fresh requires an empty or explicitly compatible target. Update requires an applicable newer generation. Repair restores the recorded generation. Both reuse committed locations. Uninstall touches only owned resources and requires separate confirmation for data removal. Resume accepts no overrides and reconstructs the original operation only from a matching protected checkpoint.

## Implement the transaction

```text
run(request, system, emit, cancel):
    op = decodeAndAuthorize(request)
    with exclusiveProductLock(trustedProductId):
        plan = freezeOrReconcile(op, system.protectedState())
        for step in plan.remaining:
            if cancel.requested and step.safeToStop: return settleCancellation(plan)
            journal.flushIntent(step, plan.identity, step.recoveryAction)
            result = step.apply(system, emit)
            if result.needsReboot: return checkpointPendingReboot(step)
            if result.failed or not step.verify(system): return recoverFromJournal(step)
            journal.flushVerified(step)
        requireVerifiedFinalStateOrRecover(plan)
        return commitAndRecordReceipt(plan)
```

Use one OS lock across all modes. If the launcher already holds it, coordinate ownership through completion without reacquiring it in a child. Fail closed on journal errors. After a crash between intent and verification, inspect live state before replaying any side effect.

| Phase | Worker action and checkpoint |
| --- | --- |
| Preflight and stage | Recheck actual privileges, free space and ownership. Stream bounded extraction into private staging and verify files before switching. |
| Prerequisites | Reuse compatible instances or run a verified vendor package with fixed local arguments. Record reboot and readiness separately. |
| Switch and start | Save recovery state, stop owned processes before replacement, switch managed files and start the intended service where applicable. |
| Commission | Verify endpoint ownership, protocol health and application access. Use the application's UI/API and protected recovery state for required database or account setup. |
| Finalize | Check immutable file hashes, selected shortcuts, registration and readiness. A running service is expected here when its SCM identity, PID and verified image match. Reject additional conflicting instances. |
| Uninstall path | Skip acquisition, startup and commissioning. Drain owned processes, remove owned resources and verify removal plus retained data. |

On failure or cancellation, preserve the first error. Undo verified reversible changes in reverse order and verify restoration. Hold for explicit recovery if external state is ambiguous. After durable commissioning, resume only unfinished finalization where safe. Never undo a shared database or reset an account as cleanup. See [readiness and recovery](preflight-and-prerequisites.md#readiness-and-recovery).

## Report outcomes and test

Emit increasing sequence numbers and actual transferred bytes per phase. Show indeterminate progress when totals are unknown. Accept cancellation only for the active transaction and defer it through unsafe steps. A disconnected UI can reconnect to the protected result. Never infer success from progress alone. Log only reviewed stage and error codes using [Installer Doctor](preflight-and-prerequisites.md#installer-doctor).

Map typed outcomes to the [engine exit contract](architecture.md). For a custom worker, use Completed (0), RebootRequired (3010), Cancelled after safe cleanup (1602), Busy (1618), and Failed or RecoveryRequired (1603 with distinct stable codes). Require a matching receipt, process result and observed postconditions. A missing receipt requires reconciliation.

| Inject through the system adapter | Assert |
| --- | --- |
| Unknown verb, replayed request or wrong manifest | No mutation |
| Two concurrent operations | One owner, one Busy result |
| Cancel during switch or crash after vendor success | Safe boundary or reconciled checkpoint, no duplicate vendor action |
| Expected service running versus wrong PID | Complete only the verified case |
| Crash after commissioning | Resume finalization twice without a duplicate registration or account change |

Repeat applicable cases through the [real Windows lifecycle run](plan.md#repeatable-lifecycle-run) before claiming runtime coverage.
