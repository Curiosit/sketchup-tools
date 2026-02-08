# Edge–Edge Fillet for SketchUp 8
# Planar-safe using point-generated curve (NO add_arc)

module EdgeEdgeFillet
  extend self

  SEGMENTS = 16

  def fillet
    model = Sketchup.active_model
    ents  = model.active_entities
    sel   = model.selection

    unless sel.length == 2 && sel.all? { |e| e.is_a?(Sketchup::Edge) }
      UI.messagebox("Select exactly TWO edges.")
      return
    end

    e1, e2 = sel.to_a
    shared = (e1.vertices & e2.vertices)[0]
    unless shared
      UI.messagebox("Edges must share a vertex.")
      return
    end

    input = UI.inputbox(["Fillet radius"], [10.mm], "Edge Fillet")
    return unless input
    r = input[0].to_f

    model.start_operation("Edge Fillet", true)

    begin
      p0  = shared.position
      p1o = e1.other_vertex(shared).position
      p2o = e2.other_vertex(shared).position

      v1 = (p1o - p0).normalize
      v2 = (p2o - p0).normalize

      normal = v1.cross(v2)
      if normal.length < 1e-6
        UI.messagebox("Edges are collinear.")
        return
      end
      normal.normalize!

      angle = v1.angle_between(v2)
      d = r / Math.tan(angle / 2.0)

      t1 = p0.offset(v1, d)
      t2 = p0.offset(v2, d)

      bisector = (v1 + v2).normalize
      center = p0.offset(bisector, r / Math.sin(angle / 2.0))

      # Build local plane transform
      xaxis = (t1 - center).normalize
      yaxis = normal.cross(xaxis)
      tr = Geom::Transformation.axes(center, xaxis, yaxis, normal)

      # Generate arc points explicitly
		# Determine correct arc direction
		v_start = (t1 - center).normalize
		v_end   = (t2 - center).normalize

		# Signed angle test
		sign = v_start.cross(v_end).dot(normal) < 0 ? -1 : 1
		theta = sign * angle

		# Generate arc points (inside corner)
		pts = []
		(0..SEGMENTS).each do |i|
		  a = theta * i.to_f / SEGMENTS
		  pt = Geom::Point3d.new(
			r * Math.cos(a),
			r * Math.sin(a),
			0
		  )
		  pts << pt.transform(tr)
		end

      # Remove original edges
      e1.erase!
      e2.erase!

      # Rebuild trimmed edges
      ents.add_line(t1, p1o)
      ents.add_line(t2, p2o)

      # Add fillet curve (planar by construction)
      ents.add_curve(pts)

    rescue => e
      UI.messagebox("Error: #{e.message}")
    ensure
      model.commit_operation
    end
  end

	if !defined?($edge_edge_fillet_ui_loaded)

	  cmd = UI::Command.new("Edge–Edge Fillet") {
		EdgeEdgeFillet.fillet
	  }

	  cmd.tooltip = "Edge–Edge Fillet"
	  cmd.status_bar_text = "Create a fillet between two selected edges"
	  cmd.menu_text = "Edge–Edge Fillet"

	  icon_path = File.dirname(__FILE__)

	  cmd.small_icon = File.join(icon_path, "edge_edge_fillet_small.png")
	  cmd.large_icon = File.join(icon_path, "edge_edge_fillet_large.png")

	  # Menu entry (optional but recommended)
	  UI.menu("Tools").add_item(cmd)

	  # Toolbar
	  toolbar = UI::Toolbar.new("Edge Fillet")
	  toolbar.add_item(cmd)
	  toolbar.restore

	  $edge_edge_fillet_ui_loaded = true
	end

end
