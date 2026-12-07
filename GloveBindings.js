.pragma library

const thumb = ["Thumb3", "Thumb2"]
const left = thumb.concat(["Little2", "Little1", "Ring2", "Ring1",
                           "Middle2", "Middle1", "Index2", "Index1", "Wrist"])
const right = thumb.concat(["Index2", "Index1", "Middle2", "Middle1",
                            "Ring2", "Ring1", "Little2", "Little1", "Wrist"])

function bonesFor(isLeft) {
    return isLeft ? left : right
}
