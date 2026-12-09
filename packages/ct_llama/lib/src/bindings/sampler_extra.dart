// llama.cpp functions not in llama_bindings.g.dart, written by hand from
// llama.h (llama.cpp, MIT license): the sampler that keeps some tokens from
// being written (the offline translator: no letters of foreign scripts).
// ignore_for_file: non_constant_identifier_names, camel_case_types

import 'dart:ffi' as ffi;

import 'llama_bindings.g.dart';

/// `llama_logit_bias`.
final class llama_logit_bias extends ffi.Struct {
  @ffi.Int32()
  external int token;

  @ffi.Float()
  external double bias;
}

@ffi.Native<ffi.Pointer<llama_sampler> Function(ffi.Int32, ffi.Int32, ffi.Pointer<llama_logit_bias>)>(
  assetId: 'package:ct_llama/llama',
)
external ffi.Pointer<llama_sampler> llama_sampler_init_logit_bias(
  int n_vocab,
  int n_logit_bias,
  ffi.Pointer<llama_logit_bias> logit_bias,
);
