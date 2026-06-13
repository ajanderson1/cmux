import CmuxMobileRPC
import CmuxMobileShellModel

extension MobileShellComposite {
    func mergeRemoteWorkspaceGroups(_ remoteGroups: [MobileSyncWorkspaceListResponse.Group]) {
        guard !remoteGroups.isEmpty else { return }
        var mergedGroups = workspaceGroups
        for remoteGroup in remoteGroups.map({ MobileWorkspaceGroupPreview(remote: $0) }) {
            if let existingIndex = mergedGroups.firstIndex(where: { $0.id == remoteGroup.id }) {
                mergedGroups[existingIndex] = remoteGroup
            } else {
                mergedGroups.append(remoteGroup)
            }
        }
        workspaceGroups = mergedGroups
    }
}
