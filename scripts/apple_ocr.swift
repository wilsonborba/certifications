import Foundation
import Vision

let image = URL(fileURLWithPath: CommandLine.arguments[1])
let expected = CommandLine.arguments[2]
let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
try VNImageRequestHandler(url: image).perform([request])
let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
guard text.contains(expected) else {
  fputs("The expected rendered UI text was not found.\n", stderr)
  exit(1)
}
print("Rendered UI assertion passed.")
