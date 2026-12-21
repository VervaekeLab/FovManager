classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestSessionIdParsing < matlab.unittest.TestCase
%TestSessionIdParsing Verify splitting typed text into session IDs.

    methods (Test)
        function idsAreSeparatedByCommasAndSpaces(testCase)
            % The input of issue #43, where the IDs after the first comma
            % were dropped.
            sessionIds = fovmanager.utility.parseSessionIds( ...
                "m1234-20240131-01, m1234-20240201-01 m1234-20240202-01,m1234-20240203-01");

            testCase.verifyEqual(sessionIds, {'m1234-20240131-01', 'm1234-20240201-01', ...
                'm1234-20240202-01', 'm1234-20240203-01'});
        end

        function quotesAndExtraSeparatorsAreRemoved(testCase)
            sessionIds = fovmanager.utility.parseSessionIds( ...
                "  'm1234-20240131-01',,  ""m1234-20240201-01""" + newline);

            testCase.verifyEqual(sessionIds, {'m1234-20240131-01', 'm1234-20240201-01'});
        end

        function oneIdIsReturnedAsIs(testCase)
            testCase.verifyEqual(fovmanager.utility.parseSessionIds('session-1'), {'session-1'});
        end

        function emptyTextGivesNoIds(testCase)
            testCase.verifyEmpty(fovmanager.utility.parseSessionIds(""));
            testCase.verifyEmpty(fovmanager.utility.parseSessionIds("  , "));
        end
    end
end
