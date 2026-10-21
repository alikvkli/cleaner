import Foundation
import MachO

struct RAMStats {
    let total: UInt64
    let used: UInt64
    let free: UInt64
    let active: UInt64
    let inactive: UInt64
    let wired: UInt64
    let compressed: UInt64
    
    var usagePercentage: Double {
        total > 0 ? Double(used) / Double(total) : 0.0
    }
}

struct DiskStats {
    let total: Int64
    let free: Int64
    let used: Int64
    
    var usagePercentage: Double {
        total > 0 ? Double(used) / Double(total) : 0.0
    }
}

final class PerformanceService {
    
    private var prevCPULoadInfo: host_cpu_load_info? = nil
    
    func getCPULoad() -> Double {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info()
        let hostPort = mach_host_self()
        
        let kerr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(hostPort, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        
        guard kerr == KERN_SUCCESS else { return 0.0 }
        
        if let prev = prevCPULoadInfo {
            let userDiff = Double(info.cpu_ticks.0 &- prev.cpu_ticks.0)
            let systemDiff = Double(info.cpu_ticks.1 &- prev.cpu_ticks.1)
            let idleDiff = Double(info.cpu_ticks.2 &- prev.cpu_ticks.2)
            let niceDiff = Double(info.cpu_ticks.3 &- prev.cpu_ticks.3)
            
            let totalDiff = userDiff + systemDiff + idleDiff + niceDiff
            prevCPULoadInfo = info
            if totalDiff > 0 {
                let load = (userDiff + systemDiff + niceDiff) / totalDiff
                return min(max(load, 0.0), 1.0)
            }
        } else {
            prevCPULoadInfo = info
        }
        return 0.1
    }
    
    func getRAMStats() -> RAMStats {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let hostPort = mach_host_self()
        
        let kerr = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(hostPort, HOST_VM_INFO64, $0, &count)
            }
        }
        
        if kerr == KERN_SUCCESS {
            let pageSize = UInt64(vm_kernel_page_size)
            let free = UInt64(stats.free_count) * pageSize
            let active = UInt64(stats.active_count) * pageSize
            let inactive = UInt64(stats.inactive_count) * pageSize
            let wire = UInt64(stats.wire_count) * pageSize
            let compressed = UInt64(stats.compressor_page_count) * pageSize
            
            let used = active + wire + compressed
            
            return RAMStats(
                total: total,
                used: used,
                free: free,
                active: active,
                inactive: inactive,
                wired: wire,
                compressed: compressed
            )
        }
        
        return RAMStats(total: total, used: 0, free: 0, active: 0, inactive: 0, wired: 0, compressed: 0)
    }
    
    func getDiskStats() -> DiskStats {
        let home = FileManager.default.homeDirectoryForCurrentUser
        if let values = try? home.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]) {
            let total = Int64(values.volumeTotalCapacity ?? 0)
            let free = values.volumeAvailableCapacityForImportantUsage ?? 0
            let used = total - free
            return DiskStats(total: total, free: free, used: used)
        }
        return DiskStats(total: 0, free: 0, used: 0)
    }
}
