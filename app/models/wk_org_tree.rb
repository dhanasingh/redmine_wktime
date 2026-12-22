# Departments as a tree: [entry, depth] in display order, parents before their
# children, ordered by position then name. Rows whose parent is unknown are
# listed at the top level.
module WkOrgTree
  def self.build(entries)
    entries = entries.to_a
    by_parent = entries.group_by { |entry| entry.department_id.presence }
    ordered = []
    seen = []
    walk = lambda do |parent_id, depth|
      (by_parent[parent_id] || []).sort_by { |e| [e.position.to_i, e.name.to_s] }.each do |entry|
        next if seen.include?(entry.id)
        seen << entry.id
        ordered << [entry, depth]
        walk.call(entry.id, depth + 1)
      end
    end
    walk.call(nil, 0)
    entries.each { |entry| ordered << [entry, 0] unless seen.include?(entry.id) }
    ordered
  end
end
