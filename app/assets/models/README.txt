The app reads its models from this folder.

currency_mobilenet.onnx   rupee notes, trained by us (AGPL-3.0, like the app)
bus_board_yolo26n.onnx    finds the route board of a bus, trained by us from Ultralytics YOLO26n (AGPL-3.0)
ocr_find.onnx             finds lines of text: PP-OCRv5_mobile_det by PaddleOCR
ocr_read_ta.onnx          reads Tamil and English: ta_PP-OCRv5_mobile_rec by PaddleOCR
                          Both by the PaddlePaddle authors, Apache License 2.0 (ocr_LICENSE.txt).
                          We changed them from Paddle to ONNX format, without any training.

How to renew them: see "Build" in app/README.md. All other models stay out of git.
