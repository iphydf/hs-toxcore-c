{-# LANGUAGE OverloadedStrings #-}
module Network.Tox.C.MachineSpec (spec) where

import qualified Data.ByteString as BS
import           Data.IORef      (modifyIORef, newIORef, readIORef)
import           Data.Word       (Word8)
import           Test.Hspec

import           Network.Tox.C

-- | Run a machine with "random" bytes that count up from the seed, and return
-- the packets it sent.
runMachine :: Word8 -> (Machine -> Tox -> IO a) -> IO (a, [(MachineIp, Port, BS.ByteString)])
runMachine seed action = do
    count <- newIORef seed
    sent <- newIORef []
    options <- defaultOptions >>= either (fail . show) return
    let callbacks = MachineCallbacks
            { machineRandom = \size -> modifyIORef count (+ 1) >> BS.replicate size <$> readIORef count
            , machineSend = \ip port packet -> modifyIORef sent ((ip, port, packet) :)
            , machineOpen = \_ _ _ -> return ()
            , machineWrite = \_ _ -> return ()
            , machineClose = \_ -> return ()
            }
    result <- withToxMachine callbacks 1000 options (\_ _ _ _ _ -> return ()) action
    (,) <$> either (fail . show) return result <*> readIORef sent

spec :: Spec
spec = describe "a machine" $ do
    it "sends its packets to the caller" $ do
        (_, sent) <- runMachine 1 $ \machine tox -> do
            toxBootstrap tox (Just "1.2.3.4") (Port 33445) (fromBytes (BS.replicate 32 9))
                `shouldReturn` Right ()
            toxMachineSetTime machine 2000
            toxEventsIterate tox `shouldReturn` Right []
        [ BS.head packet | (ip, Port 33445, packet) <- sent, toBytes ip == mapped ]
            `shouldContain` [nodesRequest]

    it "has the same key when the random bytes are the same" $ do
        let publicKey seed = fst <$> runMachine seed (const toxSelfGetPublicKey)
        first <- publicKey 1
        publicKey 1 `shouldReturn` first
        publicKey 2 >>= (`shouldNotBe` first)
  where
    mapped = BS.replicate 10 0 <> BS.pack [0xff, 0xff, 1, 2, 3, 4]
    nodesRequest = 2
